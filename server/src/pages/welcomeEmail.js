// "Welcome to Zing" email, sent once after a new account confirms its email.
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => (
  {'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'}[c]));

function roleLabel(role, ownerRequested) {
  if (role === 'Admin') return 'Admin';
  if (role === 'Owner') return 'Store owner';
  return ownerRequested ? 'Store owner (request under review)' : 'Customer';
}

function roleLine(role, ownerRequested) {
  if (role === 'Admin') return 'You can manage users, stores and requests from the admin panel.';
  if (role === 'Owner') return 'You can set up your store, add products and manage orders from the app.';
  if (ownerRequested) {
    return 'Our team is reviewing your store request. We will notify you as soon as it is approved. Meanwhile you can browse and order like any customer.';
  }
  return 'Discover local stores, order your favourites and chat with shops right from the app.';
}

function welcomeEmail({name, role, ownerRequested}) {
  const first = esc((name || '').trim().split(/\s+/)[0] || 'there');
  const label = esc(roleLabel(role, ownerRequested));
  const line = esc(roleLine(role, ownerRequested));
  const subject = 'Welcome to Zing';
  const html = `<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${subject}</title></head>
<body style="margin:0;padding:0;background:#F4F4F9;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;color:#101018;">
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#F4F4F9;padding:32px 12px;"><tr><td align="center">
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:520px;background:#FFFFFF;border-radius:20px;overflow:hidden;">
<tr><td style="background:#5856D6;padding:28px 32px;"><span style="font-size:26px;font-weight:800;letter-spacing:3px;color:#FFFFFF;">ZING</span></td></tr>
<tr><td style="padding:32px;">
<h1 style="margin:0 0 12px;font-size:24px;line-height:1.3;">Hi ${first}, welcome to Zing!</h1>
<p style="margin:0 0 20px;font-size:15px;line-height:1.6;color:#4A4A5A;">Your email is confirmed and your account is ready.</p>
<table role="presentation" cellspacing="0" cellpadding="0" style="background:#F4F4F9;border-radius:12px;width:100%;margin:0 0 20px;"><tr><td style="padding:14px 18px;font-size:14px;color:#7A7A8C;">Account type</td><td align="right" style="padding:14px 18px;font-size:15px;font-weight:700;color:#5856D6;">${label}</td></tr></table>
<p style="margin:0 0 20px;font-size:15px;line-height:1.6;color:#4A4A5A;">${line}</p>
<p style="margin:0;font-size:14px;line-height:1.6;color:#7A7A8C;">Questions? Just reply to this email or write to <a href="mailto:info@zing.xyz.lk" style="color:#5856D6;">info@zing.xyz.lk</a>.</p>
</td></tr>
<tr><td style="padding:20px 32px;background:#ECECF3;font-size:12px;color:#7A7A8C;">Zing &middot; zing.xyz.lk</td></tr>
</table></td></tr></table></body></html>`;
  const text = `Hi ${(name || '').trim().split(/\s+/)[0] || 'there'}, welcome to Zing!\n\nYour email is confirmed and your account is ready.\nAccount type: ${roleLabel(role, ownerRequested)}\n\n${roleLine(role, ownerRequested)}\n\nQuestions? Write to info@zing.xyz.lk.`;
  return {subject, html, text};
}

module.exports = {welcomeEmail, roleLabel};
