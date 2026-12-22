// "Email confirmed" landing page. Supabase redirects here after a user opens
// the link in their confirmation email. The link carries session tokens in the
// URL fragment, so the page never reads them and wipes them from the address bar.
const crypto = require('crypto');

const PATH = '/email-confirmed-379e9ff97b18a29cdc4e';
const APP_LINK = 'com.zingmarketingmastery.zing://login-callback';

const SCRIPT = "history.replaceState(null,'',location.pathname);";
const HASH = crypto.createHash('sha256').update(SCRIPT).digest('base64');

const HTML = `<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="referrer" content="no-referrer"><meta name="robots" content="noindex,nofollow">
<title>Email confirmed - Zing</title>
<style>
body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#F4F4F9;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;color:#101018}
.card{max-width:420px;margin:24px;background:#fff;border-radius:20px;overflow:hidden;text-align:center;box-shadow:0 8px 30px rgba(88,86,214,.12)}
.top{background:#5856D6;padding:24px;color:#fff;font-size:26px;font-weight:800;letter-spacing:3px}
.body{padding:36px 28px}
.tick{width:64px;height:64px;border-radius:50%;background:#E8F8EE;color:#1FA855;font-size:34px;line-height:64px;margin:0 auto 18px}
h1{font-size:22px;margin:0 0 10px}p{font-size:15px;line-height:1.6;color:#4A4A5A;margin:0 0 24px}
a.btn{display:inline-block;background:#5856D6;color:#fff;text-decoration:none;font-weight:600;padding:14px 28px;border-radius:12px}
small{display:block;margin-top:20px;color:#7A7A8C;font-size:13px}
</style></head><body><div class="card"><div class="top">ZING</div><div class="body">
<div class="tick">&#10003;</div><h1>Email confirmed</h1>
<p>Your account is ready. Open the Zing app and sign in to get started.</p>
<a class="btn" href="${APP_LINK}">Open the Zing app</a>
<small>You can close this page.</small></div></div>
<script>${SCRIPT}</script></body></html>`;

function emailConfirmed(app) {
  app.get(PATH, (req, res) => {
    res.set({
      'Content-Security-Policy':
        `default-src 'none'; style-src 'unsafe-inline'; script-src 'sha256-${HASH}'; base-uri 'none'; form-action 'none'`,
      'Referrer-Policy': 'no-referrer',
      'Cache-Control': 'no-store',
      'X-Robots-Tag': 'noindex',
    });
    res.type('html').send(HTML);
  });
}

module.exports = {emailConfirmed, PATH};
