# Verification report, 28 December 2026, second round

What was asked for in the "Final execution update", what exists, and how it was checked. Version 2.0.0 (24). The round before is in [its own report](history/VERIFICATION_2026-12-28_build22.md).

**Verified**: seen working in the running app, or for rules and servers, tested against the real thing.
**Built**: finished and covered by automated tests, but not seen working in the real situation named.
**Blocked**: needs the account owner or Google.

Test devices: Android phone CPH2687 (Android 16, Snapdragon 680) and an iPhone 17 Pro Max simulator (iOS 26.5). No real iPhone was available.

## Requirements

| # | Requirement | Cause or change | Status |
|---|---|---|---|
| 1.1 | Messages move the Create button | Messages were part of the page's layout. They now lie over it, at the very bottom, above the system bar or the keyboard, and change nothing underneath | Verified on the phone: the button is at the same place before, during and after; Undo brings the note back. With the keyboard open it sits right above it (simulator) |
| 1.2 | Code editor freezes at `<title></ti` | See [below](#the-code-editor) | Verified on the phone |
| 1.3 | Several tags | Any of the chosen tags is enough. Folder, favorites and search still narrow the result, and the counts follow | Verified, simulator: three tags on four different notes show those four |
| 1.4 | Removing a world clock | A × on every clock, with Undo. Dragging still reorders | Verified, simulator, also after a restart |
| 2 | Export with attachments | One file, or a ZIP with the note and the original files. Asked only when a note has attachments; PDF, Word, Markdown and text | Verified, simulator: a picture, a PDF and a text file. The files in the ZIP are identical to the originals, there is no JSON, and the temporary file is gone afterwards. Arabic and double names: tests |
| 3.1 | Promo code field | On the Plans page, with the steps of Google's own redemption | Verified on the phone; redeeming needs a code, see [Promo codes](#promo-codes) |
| 3.2 | "Plans & Pricing" in Settings | Near the end, with the current plan | Verified on the phone |
| 4 | Dots on sliders | Removed, the steps are still there | Verified on the phone |
| 5 | Promo codes through Google Play | See [below](#promo-codes) | Blocked: the name asked for is one character too long for Google |
| 6 | Prices | Every price comes from Google Play for the person's country. "Launch price" is a label; no earlier price is claimed | Verified on the phone |
| 7.1–7.6 | App lock and Security page | Own card and page: whole-app lock, methods, delay (at once, 30 seconds, 1, 5 or 15 minutes), and locking a note when it is closed | Verified, simulator with Face ID. On the phone Android's own prompt with its fallback appears, and cancelling is handled; the finger itself has to be the owner's |
| 7.3 | "The phone's lock wasn't confirmed" | The app lacked Android's permission for biometrics, so the system refused every prompt | Verified on the phone: the prompt appears |
| 8 | Language on the first page | Choosing only selects; Continue goes on | Verified, simulator, both languages |
| 9 | Yearly plans | `yearly` base plans next to `monthly` on `nauta_smart` and `nauta_genius`, active in 175 countries. The server knows all four and gives a year the same benefits as a month | Verified in Play Console and against the live database. No purchase was made |
| 10 | GitHub | Code on `note-it-2`, the two pages on `main` | Verified |
| 11 | Release | See [RELEASE.md](RELEASE.md) | 2.0.0 (24) is available to internal testers (Play Console, 28 December 2026, 12:46). Closed testing: countries, testers and the release are saved. Google takes it after three [declarations](../store/play/declarations.md) |

This phone's face unlock is of the kind that Android keeps for its own lock screen, so no app can use it. The app says so and offers the fingerprint.

## The code editor

**Cause.** Typing two letters such as `ti` shows the row of suggestions. With the keyboard up, that row makes the editor's window lower than the page. The editor package (`re_editor`) then scrolled to centre the cursor at a position above the start of the file, could not lay the lines out there, and started its layout again without end, several seconds for every frame.

**Fix**, in `third_party/re_editor`: a scroll target can't be above the start, and the layout restarts only when there are earlier lines to show, eight times at most.

**Measured on the phone with its own keyboard (Gboard)**, share of one processor core while typing:

| | Before | Now |
|---|---|---|
| `<title></ti` | 111–119 %, frozen for seconds | 4–14 % in three runs |
| `<title></title>` | not reachable | 5–16 % |
| Long HTML file | | 5–23 % |
| CSS, JavaScript, JSON | | 18 % or less, 44 % once at the start |

The cursor, the colors and the text were right after every run. The case is an automated test now.

## Promo codes

Facts from Google's own form in Play Console:

- A custom code has 16 characters at most. `WELCOME2027NOTEIT` has 17 and is refused.
- One promotion belongs to one subscription and to its monthly plan, gives 3 to 90 free days and allows at least 2,000 uses.
- It is for people who never had that subscription. They redeem it in Google's payment sheet, need a payment method there, and pay the normal price afterwards unless they cancel.

The app opens that sheet and shows the steps. The server gives a plan only for a purchase that Google confirms. The old table of codes and its functions are gone from the database after checking that nothing used them; subscriptions and their history stay.

## Found on the way

| Found | Fixed |
|---|---|
| The system's file picker leaves a readable copy of every picked file in the app's temporary folder, also for locked notes, whose own files are encrypted | The copy is deleted as soon as the file is imported, and old ones at the next start |
| On iPhone, a model file added by hand stayed there a second time, up to several GB | Same fix |
| Arabic minutes on the Security page were in the wrong form | "بعد دقيقة واحدة", "بعد 5 دقائق" |

## Automated checks

| Check | Result |
|---|---|
| `flutter test` | 627 passed, none skipped |
| `dart analyze` | No errors or warnings |
| Database rules | 111 checks passed |
| Server functions | 4 tests with 17 steps passed; requests without a sign-in are refused |
| Release bundle | Signature valid, every native library fits 16 KB pages, no secret keys and no promo code inside |

## Not verified

- A real purchase, renewal, refund or promo code through Google Play
- The sign-in email arriving, and sync between two real devices through the live project
- Widgets on an Android home screen, and the new sounds on the phone
- An alarm after the phone restarts
- The High AI options on a phone
- Anything on a real iPhone. Apple purchases are written but switched off
