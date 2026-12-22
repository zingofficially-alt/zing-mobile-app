# zing

MARKETING MASTRY

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Secrets / API keys

API keys are kept out of source control in a git-ignored `.env` file at the
project root.

1. `cp .env.example .env` and fill in the values.
2. Run Flutter with the file: `flutter run --dart-define-from-file=.env`
   (the VS Code "ZING" launch configs already pass this flag).
3. Android reads `.env` automatically during the Gradle build.
4. iOS: run `pod install` in `ios/` after editing `.env`; it generates the
   git-ignored `ios/Flutter/Secrets.xcconfig` used by `Info.plist`.

Never commit `.env`.

## Database migrations

SQL lives in `supabase/migrations` and is applied in order:

| File | Adds |
|---|---|
| `0001_schema.sql` | Tables, Row Level Security, storage buckets |
| `0002_recommendations.sql` | `recommend_products()` |
| `0003_order_delivery.sql` | Delivery fee/address, storage policies |
| `0004_order_rules.sql` | `place_order()`, order status rules and history, stock reservation, order notifications, store opening hours |
| `0005_store_expiry.sql` | `expire_store_access()` (daily, pg_cron) and re-activation on payment |
| `0006_privacy_and_uploads.sql` | Profiles readable only by people you trade or chat with, `store_owner_info()`, per-bucket upload rules |
| `0007_close_remaining_gaps.sql` | Only approved Owners can create stores, only admins change `is_active` or delete orders, notifications can only be marked read |
| `0008_accounts_and_store_access.sql` | Users cannot create or delete their own profile row, owner sign-up requests (`review_owner_request()`), upsert uploads work in public buckets, `set_store_access()` for admins |
| `0009_history_limits_and_chat.sql` | Orders and payments survive store/account deletion, owners cannot set their registration fee, lapsed owners cannot edit products, value checks, indexes, `updated_at`, chat last seen, upload size/type limits |
| `0010_push_notifications.sql` | `device_tokens`, `register_device()`, and a push for every new notification and chat message (sent through the Node API) |
| `0011_receipts_admin_alerts_currency.sql` | Currency LKR, `payment_receipts` + private `payment-receipts` bucket and `review_payment_receipt()`, admin notifications (owner requests, new stores, receipts, daily summary), `run_daily_jobs()` (access reminders, expiry, summary) |

Apply one with the Supabase CLI, or `node server/scripts/db-apply.js supabase/migrations/0004_order_rules.sql`.

Orders are created only through `place_order()`: the database prices the items,
checks and reserves stock and adds the delivery fee, so the app cannot set a
price. A customer can cancel only a Pending order; the store moves it one step
at a time or cancels it, and cancelling puts the stock back.

Notifications reach the open app through Supabase Realtime.

### Phone push (app closed)

Pushes go out through Firebase Cloud Messaging. Only messaging uses Firebase;
all data stays on Supabase. Each new notification row and each chat message
is sent by the database (pg_net) to the Node API's `POST /internal/push`, which
sends it to the user's phones and forgets tokens that no longer work.

1. Firebase console: create a project (or reuse one) and add an Android app
   (package name from `android/app/build.gradle`) and an iOS app (bundle id).
   For iOS, upload an APNs key under Project settings > Cloud Messaging.
2. App `.env`: fill in the `FIREBASE_*` values from Project settings > General.
   Without them the app builds and runs, just without push.
3. Server (Railway): set `FCM_SERVICE_ACCOUNT` (Project settings > Service
   accounts > Generate new private key; paste the JSON on one line or as
   base64) and `PUSH_WEBHOOK_SECRET` (a random string of 16+ characters).
4. Supabase: enable the `pg_net` extension, apply `0010`, then run in the SQL
   editor:

   ```sql
   insert into private.push_config(url, secret)
   values ('https://<your Railway URL>/internal/push', '<PUSH_WEBHOOK_SECRET>')
   on conflict (id) do update set url = excluded.url, secret = excluded.secret;
   ```

The Settings switch "Notifications" turns push on or off for that phone.

### Store access payments

Owners pay the access fee by bank transfer, then upload a photo of the
receipt on Renew access. Admins see it under More > Payment receipts (and in
Needs attention on Overview). Approving it records a payment and turns the
store on for 30 days; rejecting it sends the owner the reason.

`run_daily_jobs()` runs once a day: it reminds owners 3 days before access
ends, hides stores whose access ran out and tells the owner, and sends admins
a daily summary. pg_cron schedules it at 01:00 UTC when the extension is on;
the Node API also calls it hourly (it does nothing if today's run is done), so
it still runs without pg_cron. Set `DAILY_JOBS=off` on Railway to stop that.

### Sign-in setup in the Supabase dashboard

These are dashboard settings, not code:

1. **Password reset and social sign-in link.** Authentication > URL
   Configuration > Redirect URLs: add
   `com.zingmarketingmastery.zing://login-callback`. The reset email then
   opens the app on "Choose a new password".
2. **Google / Apple.** Authentication > Providers: turn on Google (client IDs
   from Google Cloud) and Apple (Services ID and key from Apple Developer).
   Then set `OAUTH_REDIRECT_URL=com.zingmarketingmastery.zing://login-callback`
   in the app `.env`; the Google and Apple buttons only show when it is set.
3. **Phone codes.** Authentication > Providers > Phone: turn it on and pick an
   SMS provider (Twilio, MessageBird, Vonage or Textlocal) with its keys. Until
   then phone sign-in cannot send codes.
4. **Email.** The built-in mailer only sends to team members and a few emails
   an hour. Add your own SMTP under Authentication > Emails before launch.

## Server (Railway)

`server/` is a small Express API for the jobs that need admin rights or a
secret: deleting an account, an admin creating users, recording recommendation
events, `GET /recommendations`, `POST /translate` (chat translation) and
`GET /directions` (the route to a store), so those API keys never ship in the app. Everything else goes from the app to
Supabase directly, protected by Row Level Security and the SQL rules above.

Deploy on Railway:

1. New service from this repo, root directory `server` (`railway.json` sets the
   start command and the `/health` check).
2. Set the variables listed in `server/.env.example`
   (`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are required; the server
   exits at start-up if they are missing).
3. Put the public URL in the app's `.env` as `API_BASE_URL` and rebuild the app.
4. Check `GET <url>/health` returns `{"ok":true,"supabase":true,...}`. Its
   `features` object says which optional keys are set (`translate`,
   `directions`, `push`) without showing their values.

## Website (Railway)

https://zing.xyz.lk is this app built for the web. It is a second Railway
service from this repo, next to the API:

1. Root directory `/`. Railway builds the file named in the variable
   `RAILWAY_DOCKERFILE_PATH=deploy/web/Dockerfile`; the health check path is
   `/health`.
2. Variables: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `API_BASE_URL` and
   `PORT=8080`, plus `GOOGLE_MAPS_API_KEY` for maps. They end up in public
   JavaScript, so never add the service_role key here. Changing one needs a
   redeploy.
3. On the API service, set `CORS_ORIGINS=https://zing.xyz.lk`, or browsers
   cannot call it.
4. In Supabase > Authentication > URL Configuration, the Site URL is
   `https://zing.xyz.lk`. Confirmation emails open it: people who signed up in
   the phone app see "Email confirmed", people who signed up on the site land
   signed in.

## Tests

| What | Command |
|---|---|
| App models | `flutter test` |
| Server routes | `cd server && npm ci && npm test` |
| Database rules | `PGHOST=127.0.0.1 PGUSER=postgres supabase/tests/run.sh` (any local Postgres; it builds a throwaway database per suite with stand-ins for Supabase's auth and storage) |

The SQL suites cover order pricing, stock and cancellation, store expiry,
profile privacy, upload rules, the permission gaps closed in `0007`, the
account and store-access rules in `0008` and the history, limits and chat
rules in `0009`, push in `0010` and receipts, admin alerts and daily jobs in
`0011`. They
run on plain Postgres, so they do not prove behaviour on a real Supabase
project (PostgREST, Realtime, the storage API, pg_cron): check those on a
staging project before going live.
