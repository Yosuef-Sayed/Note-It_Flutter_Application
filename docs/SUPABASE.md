# Cloud (Supabase)

An account is optional. Without the two values below, the app is built without any cloud features and says so in **Settings → Account & sync**.

## What runs there

| Part | Where |
|---|---|
| Tables, access rules, plans, storage limits, promo codes | [supabase/migrations](../supabase/migrations) |
| `verify-purchase` | Asks Google whether a purchase is real, then gives the account its plan |
| `play-notifications` | Hears from Google Play about renewals, cancellations and refunds |
| `jobs` | Morning emails, purchases that need checking again, files nobody owns any more |
| `delete-account` | Deletes an account with its files |
| Sign-in emails | [supabase/templates](../supabase/templates) |

The rules that matter:

- Every row belongs to an account, and row level security shows and changes only a person's own. The app can't write to `entitlements`; only the functions can, after asking the store.
- Changes go through `push_changes`, which checks the version each change is based on, the size of the account's text, and that lists, tags and parents belong to the same person.
- A file is uploaded only after `begin_upload` has reserved the space for its exact size and hash. The bucket `media` is private; downloads use links that expire.
- When a plan ends, the account is Basic again at that moment (`private.plan_of` looks at the time, not at a job). Nothing is deleted: files stay downloadable, new uploads stop.

## Plans

Defined once, in the first migration: Basic (25 MB text), Smart (250 MB text, 2 GB files of up to 25 MB), Genius (1 GB text, 10 GB files of up to 50 MB). What a plan unlocks in the app is in [plan.dart](../lib/features/plans/plan.dart). Prices live in the store only.

## Building the app with the cloud

`env/local.json` (git-ignored, see [env/example.json](../env/example.json)) holds the project URL and the **publishable** key. That key is meant to be public. The secret key never goes into the app or this repository.

```bash
flutter run --dart-define-from-file=env/local.json
```

## Setting up a project

1. Apply the migrations in order (`supabase db push`).
2. Deploy the functions. `play-notifications` and `jobs` check their callers themselves, so they are deployed with `--no-verify-jwt`.
3. **Authentication → Emails**: paste each file of `supabase/templates` with its subject from `subjects.json`, after `npx deno run -A supabase/templates/build.ts`. New people get "Confirm sign up", returning ones "Magic link". The codes are valid for an hour. Set up SMTP on the same page.
4. **Edge Functions → Secrets**, entered by hand and nowhere else:

| Secret | For |
|---|---|
| `SMTP_USER`, `SMTP_PASSWORD` | Morning emails. For Gmail, an app password |
| `GOOGLE_SERVICE_ACCOUNT` | The JSON key of a service account that may see orders and subscriptions in Play Console |
| `PLAY_PUSH_ACCOUNT` | The email of the service account that signs Google's messages to `play-notifications` |
| `APPLE_ISSUER_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY`, `APPLE_ENVIRONMENT` | Later, for the App Store |

Until a secret is there, the function that needs it answers that it isn't set up, and changes nothing.

The jobs run by themselves (`pg_cron`): emails every 15 minutes, purchases hourly, files nightly.

## Promo codes

Made in the SQL editor, by the owner only:

```sql
-- one code for 30 days of Smart
select * from private.create_codes(p_plan => 'smart', p_days => 30);
-- five codes for a year of Genius, usable until March
select * from private.create_codes(5, 'genius', p_days => 365, p_expires_at => '2027-03-01');
-- 50 % off through an offer that exists in Play Console
select * from private.create_codes(p_plan => 'smart', p_kind => 'percent', p_percent => 50,
                                   p_offer_tag => 'half-price', p_max_uses => 100, p_code => 'LAUNCH50');
```

A free code gives the account a plan until a date and never touches Google Play. A discount only names an offer of the subscription; the payment itself is Google's. Codes can be limited to email addresses or new accounts, work once per account, and too many wrong tries are stopped.

## Tests

```bash
sh supabase/tests/run.sh         # tables, access rules, limits, codes, races; needs a local Postgres
sh supabase/tests/functions.sh   # the functions, against a throwaway Postgres
```

`test/features/sync_*_test.dart` runs the app's own sync engine for several devices against the same database.

## Limits to know

- The free Supabase plan has 500 MB of database, 1 GB of files and 5 GB of downloads a month. That carries text for a good while, but not the files a paid plan promises: move to a paid Supabase plan before selling one.
- Gmail sends about 500 emails a day and isn't made for this. A mail service such as Resend or Postmark needs only other SMTP values.
- Supabase limits sign-in emails per hour (**Authentication → Rate limits**, currently 30).
