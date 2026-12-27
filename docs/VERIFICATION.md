# Verification report, 27 December 2026

What was asked for, what exists, and how it was checked. Earlier reports are in [history](history/VERIFICATION_2026-12-19_and_26.md).

**Verified**: seen working in the running app, or for rules and servers, tested against the real thing.
**Built**: finished and covered by automated tests, but not seen working in the real situation named.
**Blocked**: needs the account owner or Google.
**Not done**: not built.

Test devices: Android phone CPH2687 (Android 16, 7.4 GB usable memory, Snapdragon 680); iPhone 17 Pro Max and iPad Pro 13-inch simulators (iOS 26.5). No real iPhone was available.

## Requirements

| # | Requirement | Status | How it was checked, what is missing |
|---|---|---|---|
| 2 | Scanner in Tools and in notes, three options | Verified, partly | Light option on the phone: Arabic table 72 s, mixed page 47 s, English minutes 62 s without a mistake. Pages came from photos already taken; the camera itself was not used. High was never run on a phone |
| 3 | Arabic organizer models inside three options | Verified, partly | Low on the phone, Low and Mid on the simulator. High was measured on a computer only |
| 4 | Whisper Large V3, three options, warnings, memory rules | Verified, partly | Low and Mid on the phone. High needs more memory than the phone has; the app refuses it there |
| 5 | Organizer rebuilt | Verified | See [Organizer](#organizer) |
| 6 | Finding models already on the device | Verified | Phone and simulator |
| 7 | Plans, billing, promo codes | Built | Rules, downgrade and promo codes tested against the server functions. No purchase was made: the products don't exist in Play Console yet |
| 8 | Home-screen widgets | Built | Seen on the iOS simulator in English. Not placed on an Android home screen |
| 9 | Private notes | Verified | Whole flow on the simulator |
| 10 | Card styles, custom color | Verified | Both devices |
| 11 | Performance | Verified | See [Performance](#performance) |
| 12 | The 83 reported issues | 67 verified, 16 by tests only | See [Reported issues](#reported-issues) |
| 13 | Supabase | Built | Database, functions, jobs and emails are live. Sync tested with several devices against a local copy of the same database. Nobody has signed in to the live project yet |
| 14 | Google Play | Blocked | Signed bundle ready, listing written. Creating the app needs the owner's legal declarations |
| 15 | New branding | Verified | App, icon files, splash, widgets, emails, store pictures |
| 16 | Screenshots and store pictures | Verified | [store](../store/README.md). Every one shows the running app |
| 17 | Regression testing | Partly | This report |
| 18 | Portfolio and CV | Verified | Changed on disk, built and looked at in both languages. Not deployed |
| 19 | LinkedIn post | Verified | Saved as a draft in LinkedIn. Not published |

## Automated checks

| Check | Result |
|---|---|
| `flutter test` | 437 passed, none skipped |
| `flutter analyze` | No errors or warnings |
| Database rules on Postgres | 118 passed when the schema was applied |
| Server functions against the database | Passed when deployed |
| 275 packages against the OSV vulnerability list | None known |
| Secrets in the git history | None |
| Release bundle | Signature valid, version 2.0.0 (20), every native library fits 16 KB pages, no secret keys inside |

## Organizer

- A recording of silence, a single dot or noise never reaches the model.
- Every entry must point at words that are in the transcript. Dates and times are read from those words by code, not by the model.
- On the phone, "I need to finish my Flutter project tomorrow, buy groceries on Friday, and I also want to remember this idea for a new application that suggests recipes" became a task for tomorrow, a shopping list for Friday and an idea.
- Arabic recordings gave the right entries on the phone. With the Low speech option «كمان ٣ أيام» was once misheard; no date was invented.
- Saying the same thing again marks it as already on the list instead of adding it twice.
- Results per option are in [AI_MODELS.md](AI_MODELS.md).

## Performance

Measured on the phone with a profile build.

| | Before | After |
|---|---|---|
| App's own start-up work | 420 ms | 250 ms |
| First frame, counted from Dart's start | 1000 ms | 650 ms |
| Whole launch as Android counts it | 2.5 to 3.5 s | 1.9 to 4.3 s |
| Memory after start | 279 MB | 241 MB |
| Frames drawn in 4 s while nothing moves | 393 | 124 |
| Ten seconds of speech to text, Low | 50 s | 25 to 32 s, 59 s on a hot phone |

Scrolling takes 6 to 11.5 ms a frame. That is smooth at 60 Hz and not at the phone's highest rate.

## Security

| Found | Fixed |
|---|---|
| The alarm plugin left its receiver open: any app on the phone could ring or silence alarms | Closed, with a test on the manifest |
| Plugins asked for access to all photos, videos, audio and Do Not Disturb | Taken out |
| A closing scan could delete the pages of the next one | Every scan has its own folder |

In place since earlier: row-level security on every table with ownership checks, private file storage with server-checked limits, entitlements that only the server can write, notes encrypted with AES-256-GCM (key wrapped with Argon2id and the phone's keystore), checked file hashes for every model, limits on imported archives, and no note text in logs or on the lock screen for private notes.

## Reported issues

All 83 have been changed in the app. **Verified** items were seen working in this version. **Tests only** means automated tests pass, but nobody has watched it happen on a device.

| # | Issue | Status | How |
|---|---|---|---|
| 1 | Review on an empty deck shows an empty-deck message | Verified | Simulator |
| 2 | Text colors in Review and Done | Tests only | The Review button was also seen |
| 3 | Holding a deck shows its options | Verified | Simulator |
| 4 | Flashcard review reminder | Tests only | Not seen arriving on a device |
| 5 | Automatic review reminders | Tests only | Same |
| 6 | Month, Week, Day, Agenda labels centered | Verified | Both devices, both languages |
| 7 | System, Light, Dark aligned | Verified | Both devices |
| 8 | Alignment on other screen sizes | Verified | Phone, large phone, tablet; 25 screens tested with large text |
| 9 | Stopwatch ring that jumped at one minute | Verified | Removed |
| 10 | Timer ring evenly colored | Verified | Simulator |
| 11 | Timer finish screen follows the theme | Verified | Simulator and phone, dark |
| 12 | Minutes roll from 00 to 59 | Verified | Simulator |
| 13 | Same check on the other wheels | Verified | Hours and seconds |
| 14 | Hours, Minutes, Seconds labels | Verified | Both languages |
| 15 | Keyboard no longer covers the label field | Verified | Simulator |
| 16 | Timer and alarm permissions | Verified | Both devices |
| 17 | Permissions are explained first | Verified | Both devices |
| 18 | Guides to the settings for exact and full-screen alarms | Tests only | The explanation was seen; the jump to Android's settings was not tried |
| 19 | No claim that an app can force a permission | Verified | A timer still starts after "Not now" |
| 20 | Alarms with the screen off | Verified | Phone locked, screen off, app closed: timer, reminder and alarm came on time, woke the screen, and Stop worked without unlocking |
| 21 | Alarms with the app closed | Verified | Phone, app swiped away: alarm, timer and reminder rang on the minute with sound |
| 22 | Pinned notification for timer, stopwatch, Pomodoro | Verified | Timer on the phone; the other two by tests |
| 23 | One notification that is updated | Tests only |  |
| 24 | No repeated alerts | Tests only |  |
| 25 | Notifications end when they should | Verified | Phone, Stop and Snooze |
| 26 | Reminder 10 minutes before an alarm | Tests only |  |
| 27 | Cancel in that reminder | Tests only |  |
| 28 | Flashcard reminders | Tests only | Same as 4 |
| 29 | Automatic reminders for tasks and events | Verified | A task reminder arrived on time on the phone |
| 30 | Reset instead of a second Undo | Verified | Simulator |
| 31 | Holding a counter shows its options | Verified | Simulator |
| 32 | Buttons stay active on empty fields | Verified | Simulator |
| 33 | Clear message instead | Verified | Simulator |
| 34 | Same rule across the app | Verified | Simulator |
| 35 | New tag from a task | Verified | Simulator |
| 36 | Empty items are removed | Verified | Notes on the simulator; other items by tests |
| 37 | Drafts and attachments are kept | Verified | A note with only a picture survived a restart |
| 38 | Custom order | Verified | Simulator, kept after a restart |
| 39 | Drag and drop | Verified | Tasks, attachments, calendar, matrix; other lists by tests |
| 40 | All draggable items and targets | Tests only | Each list has a test; not every one was dragged by hand |
| 41 | Display size applies about a second later | Verified | Simulator |
| 42 | Notebook lines stay put while typing | Verified | Simulator |
| 43 | Notebook lines are stable | Verified | Also around pictures |
| 44 | Dragging attachments | Verified | Simulator |
| 45 | Attachments between lines | Verified | Simulator |
| 46 | Holding an attachment offers Delete | Verified | Simulator |
| 47 | Long code notes | Verified | 780 lines pasted, edited and reopened |
| 48 | Code notes have their own look | Verified | Simulator |
| 49 | New note and New task buttons at the bottom | Verified | Both devices |
| 50 | Keyboard stays open | Verified | Simulator |
| 51 | Arabic in PDF files | Verified | Exported file opened and read |
| 52 | Right-to-left in PDF files | Verified | Same, with English and emoji in the text |
| 53 | Files exported with their note | Tests only |  |
| 54 | Names and links kept in the archive | Tests only |  |
| 55 | Every import and export format | Tests only | Full backup also done by hand |
| 56 | Data stays intact | Verified | A deleted note came back from a backup, nothing doubled |
| 57 | System language follows the device | Verified | Simulator set to Arabic |
| 58 | English and Arabic complete | Verified | Same keys in both, checked by a test |
| 59 | Right-to-left everywhere | Verified | All main screens in Arabic on both devices |
| 60 | Mixed text and numbers | Verified | Tags, quotes, dates and pasted paragraphs corrected |
| 61 | Your changes in `home_shell.dart` | Verified | Kept |
| 62 | Size and look of the wave | Verified | Kept |
| 63 | Its code | Verified | Draws less while nothing moves |
| 64 | Tools button in the same place | Verified | Both devices |
| 65 | App bars line up | Verified | Both devices |
| 66 | Notes stay when switching to the list | Verified | Simulator |
| 67 | Both layouts, empty and full | Verified | Simulator |
| 68 | Filters and order kept | Verified | Simulator |
| 69 | Account is optional | Verified | Fresh install on the tablet simulator |
| 70 | Sign in and Create account on the welcome screens | Verified | Same |
| 71 | Never forced | Verified | Same |
| 72 | AI in the note toolbar | Verified | Summarize, with the on-device model |
| 73 | Translation removed from the toolbar | Verified | Simulator |
| 74 | Translation code removed | Verified | None left; users keep their glossary data |
| 75 | Arabic organizer in its place | Verified | Phone and simulator |
| 76 | Model pages load | Verified | Phone and simulator |
| 77 | Progress is shown | Verified | Simulator |
| 78 | Download states | Tests only | A normal download was also done by hand |
| 79 | Files are checked | Verified | Size and SHA-256 before a model is used |
| 80 | Cancel, retry, resume | Tests only |  |
| 81 | No false "installed" | Tests only |  |
| 82 | Shorter messages without Undo | Verified | Set to 1.9 and 2.3 seconds |
| 83 | Undo messages unchanged | Verified | 5 seconds |

## Not verified

- An alarm after the phone restarts
- The scanner's camera, and recording with the microphone in this version
- Sign-in with a real email code, sync with the live project, a real purchase
- Widgets on an Android home screen; Arabic widgets on iOS; lock-screen widgets
- The High AI options on any phone
- Anything on a real iPhone. Apple purchases are written but switched off
