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

Rows of `public.plans`. The server enforces them; [plan.dart](../lib/features/plans/plan.dart) only describes them to people.

| Plan | Notes, tasks, cards and other records | Files | Price a month |
|---|---|---|---|
| Basic | 25 MB | 50 MB | Free |
| Smart | 125 MB | 250 MB | $4 |
| Genius | No limit | 1 GB | $6 |

One file can be up to 50 MB on every plan, which is also what a free Supabase project accepts. `price_cents` is there to work out what a promo code leaves to pay; people are charged the store's price in their country. The space in use is counted by the database itself (`private.accounts`, `private.media_used`), never taken from the app. Over the limit nothing is deleted and everything can still be read, changed to something smaller, and downloaded; only new content waits on the phone.

## Connecting a phone

The first time a phone with notes of its own signs in, nothing is sent or fetched. The app shows what is on the phone and what is in the account (`account_contents`) and asks:

- **Keep and sync**: everything on the phone is queued for the account, and the account's rows arrive. Folders and tags of the same name become one. A note changed in both places exists twice afterwards, so nothing is lost.
- **Replace**: a backup of the phone is written to the app's own folder first. Then all rows of the account are fetched to a file, and only when that worked are they put in place in one database transaction. If anything fails before, the phone is as it was. The copy can be restored or deleted under **Settings → Backup**.

A phone without notes just receives the account. The same question comes up when another account signs in on the phone.

People can turn automatic sync off or slow it down (15 minutes, an hour, a day). The app syncs while it is open and when it is opened; it doesn't promise anything about the background, where the system decides.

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
select * from private.create_codes(p_plans => '{smart}', p_days => 30);
-- five codes for a year of Genius, usable until March
select * from private.create_codes(5, '{genius}', p_days => 365, p_expires_at => '2028-03-01');
-- 50 % off either plan, through an offer that exists in Play Console
select * from private.create_codes(p_plans => '{smart,genius}', p_kind => 'percent', p_percent => 50,
                                   p_offer_tag => 'half-price', p_max_uses => 100, p_code => 'LAUNCH50');
```

The server works out what is left to pay for the chosen plan. If that is nothing, it gives the plan for the code's number of days itself: the store isn't opened, no payment method is asked for, and the plan is recorded as `source = 'promo'`, never as a purchase. If something is left, only the store can take it, so the answer names the store offer the app then buys normally.

Each code works once per person. The address is remembered as a keyed fingerprint, so deleting the account and signing up again doesn't make a code new, and neither do dots or `+something` in a Gmail address. After ten wrong tries an hour passes before the next. `private.promo_redemptions` has every use with the price and what was left to pay, `private.promo_log` every try.

`WELCOME2027NOTEIT` comes with the migrations: 100 % off, Smart or Genius, for 30 days, for the first 200 people, until the end of 2027. To change it:

```sql
update private.promo_codes set days = 60, max_uses = 500, expires_at = '2027-07-01' where code = 'WELCOME2027NOTEIT';
update private.promo_codes set disabled = true where code = 'WELCOME2027NOTEIT';  -- stops it
```

Apple doesn't allow codes of one's own to unlock things in an app. Before a version for the App Store, this field has to go there or use Apple's offer codes.

## Tests

```bash
sh supabase/tests/run.sh         # tables, access rules, limits, codes, races; needs a local Postgres
sh supabase/tests/functions.sh   # the functions, against a throwaway Postgres
```

`test/sync` runs the app's own sync engine for several devices against the same database.

## Limits to know

- The free Supabase plan has 500 MB of database, 1 GB of files and 5 GB of downloads a month. That carries text for a good while, but not the files a paid plan promises: move to a paid Supabase plan before selling one.
- Gmail sends about 500 emails a day and isn't made for this. A mail service such as Resend or Postmark needs only other SMTP values.
- Supabase limits sign-in emails per hour (**Authentication → Rate limits**, currently 30).
