// Supabase "Send SMS" auth hook. Supabase generates the one-time code and calls
// this function; we deliver it through text.lk (sender ID: ZING).
// Secrets (set with `supabase secrets set`): SEND_SMS_HOOK_SECRET,
// TEXTLK_API_TOKEN, TEXTLK_SENDER_ID.
import { Webhook } from "https://esm.sh/standardwebhooks@1.0.0";

const fail = (status: number, message: string) =>
  new Response(JSON.stringify({ error: { http_code: status, message } }), {
    status,
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method !== "POST") return fail(405, "POST only");
  const payload = await req.text();
  const secret = (Deno.env.get("SEND_SMS_HOOK_SECRET") ?? "").replace("v1,whsec_", "");
  const token = Deno.env.get("TEXTLK_API_TOKEN");
  if (!secret || !token) return fail(500, "SMS is not configured.");

  let event: { user: { phone: string }; sms: { otp: string } };
  try {
    event = new Webhook(secret).verify(payload, Object.fromEntries(req.headers)) as typeof event;
  } catch {
    return fail(401, "Invalid signature.");
  }

  // text.lk wants the number without "+", e.g. 94771234567.
  const recipient = event.user.phone.replace(/\D/g, "");
  if (!/^94\d{9}$/.test(recipient)) return fail(400, "Only Sri Lankan numbers are supported.");

  const res = await fetch("https://app.text.lk/api/v3/sms/send", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
      Accept: "application/json",
    },
    body: JSON.stringify({
      recipient,
      sender_id: Deno.env.get("TEXTLK_SENDER_ID") ?? "ZING",
      type: "plain",
      message: `Your Zing verification code is ${event.sms.otp}. Do not share it with anyone.`,
    }),
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok || body.status === "error") {
    console.error("text.lk rejected the message", res.status, body.message);
    return fail(502, "Could not send the SMS. Try again shortly.");
  }
  return new Response("{}", { headers: { "Content-Type": "application/json" } });
});
