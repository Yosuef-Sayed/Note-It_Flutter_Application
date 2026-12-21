# Supabase setup

Cloud sync is optional; without configuration the app runs fully local and shows "Cloud sync is not available in this build".

## 1. Project & schema

1. Create a project (free tier is enough for text sync).
2. SQL editor → run `supabase/migrations/20261219000000_init.sql` (or `supabase db push` with the CLI).
   It creates tables with RLS on every table, the `push_changes` RPC, the entitlements table (no client write access), notification preferences, and the private `media` storage bucket with entitlement-gated policies.

## 2. Auth

- Authentication → Providers → Email: enabled, "Confirm email" on.
- URL configuration: set the Site URL; add redirect URLs if you add deep-link password reset.
- Password policy: minimum 8 characters (the app enforces 8 too).

## 3. App configuration

`env/dev.json` / `env/prod.json` (git-ignored):

```json
{ "SUPABASE_URL": "https://<ref>.supabase.co", "SUPABASE_ANON_KEY": "<publishable/anon key>", "MEDIA_SYNC_PRODUCT_ID": "" }
```

Only the publishable/anon key goes into the app. **Never** put the service-role key in the app or in this file.

## 4. Edge Functions

```bash
supabase functions deploy verify-purchase
supabase functions deploy delete-account
supabase functions deploy email-digest --no-verify-jwt
supabase secrets set MEDIA_SYNC_PRODUCT_ID=… ANDROID_PACKAGE_NAME=com.yousefsayed.noteit GOOGLE_SERVICE_ACCOUNT_JSON='…' \
  APPLE_BUNDLE_ID=com.yousefsayed.noteit APPLE_ISSUER_ID=… APPLE_KEY_ID=… APPLE_PRIVATE_KEY='…' APPLE_ENVIRONMENT=Production \
  RESEND_API_KEY=… EMAIL_FROM='Note It! <reminders@your-domain>' CRON_SECRET=…
```

Schedule `email-digest` every 15 minutes (Integrations → Cron) with header `x-cron-secret: <CRON_SECRET>`.

## Free-tier notes

Text sync is small (rows of text, incremental pulls). Watch: database size (500 MB), egress, Edge Function invocations, and your email provider's free quota. If a quota is hit, sync errors back off and **local data is unaffected**.
