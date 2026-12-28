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

| Plan | Notes, tasks, cards and other records | Files |
|---|---|---|
| Basic | 25 MB | 50 MB |
| Smart | 125 MB | 250 MB |
| Genius | No limit | 1 GB |

One file can be up to 50 MB on every plan, which is also what a free Supabase project accepts. The space in use is counted by the database itself (`private.accounts`, `private.media_used`), never taken from the app. Over the limit nothing is deleted and everything can still be read, changed to something smaller, and downloaded; only new content waits on the phone.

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

## What the stores sell

`private.store_products` says which plan a purchase gives. The same plan is the same row of limits, however it is paid for:

| Plan | Google Play | App Store (switched off) | US price |
|---|---|---|---|
| Smart, monthly | `nauta_smart`, base plan `monthly` | `nauta_smart` | $4 |
| Smart, yearly | `nauta_smart`, base plan `yearly` | `nauta_smart_yearly` | $30 |
| Genius, monthly | `nauta_genius`, base plan `monthly` | `nauta_genius` | $6 |
| Genius, yearly | `nauta_genius`, base plan `yearly` | `nauta_genius_yearly` | $50 |

The prices are here to read, not to use: the app shows what Google Play answers for the person's country, and shows no price when it doesn't answer. A purchase of anything that isn't in the table is refused.

The app never says what someone has bought. It hands over the purchase token, `verify-purchase` asks Google about it, and `srv_apply_purchase` writes down the answer: plan, period, free trial, whether it renews and what follows. Renewals, cancellations, failed payments and refunds arrive through `play-notifications`, and `jobs` asks again every hour about whatever should have changed and didn't.

## Promo codes

They belong to Google Play. There is no table of codes here, and no way to get a plan without a purchase that Google confirms. The first version had both; migration `years_and_play_codes` removed them before anyone had used a code.

A code is made in Play Console under **Monetize with Play → Promo codes**. What Google allows, as of December 2026:

- A code of your own (letters and numbers) has at most **16 characters** and at least **2,000 uses**. Single-use codes are the other kind.
- It gives 3 to 90 free days of **one** subscription, on its backwards-compatible base plan, which is `monthly`. Two plans need two codes.
- It is for people who never had that subscription. A payment method is needed, and the plan renews at the full price unless they cancel.
- Name, kind and number of uses can't be changed later. A code can be paused or ended.

People type the code inside Google's own payment sheet (payment method → **Redeem code**). **Plans → Have a promo code?** in the app explains it, copies the code and opens that sheet. A single-use code can also be redeemed on `play.google.com/redeem`, and the app opens that page too. The purchase then reaches the server like any other. `store_purchases.promo_code` keeps the code's name, or `one-time`, to see what a campaign brought.

## Tests

```bash
sh supabase/tests/run.sh         # tables, access rules, limits, purchases, races; needs a local Postgres
sh supabase/tests/functions.sh   # the functions, against a throwaway Postgres
```

`test/sync` runs the app's own sync engine for several devices against the same database.

## Limits to know

- The free Supabase plan has 500 MB of database, 1 GB of files and 5 GB of downloads a month. That carries text for a good while, but not the files a paid plan promises: move to a paid Supabase plan before selling one.
- Gmail sends about 500 emails a day and isn't made for this. A mail service such as Resend or Postmark needs only other SMTP values.
- Supabase limits sign-in emails per hour (**Authentication → Rate limits**, currently 30).
