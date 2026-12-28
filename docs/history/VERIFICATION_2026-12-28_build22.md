# Verification report, 28 December 2026

What was asked for in the last round, what exists, and how it was checked. Version 2.0.0 (22). The 83 issues of the round before are in [the report of 27 December](VERIFICATION_2026-12-27.md).

> **Correction:** row 3.5 below was wrong. The editor was typed into with hardware key events, which never show the suggestion row, and that row was what froze the phone. The real cause and the fix are in [the next report](../VERIFICATION.md#the-code-editor).

**Verified**: seen working in the running app, or for rules and servers, tested against the real thing.
**Built**: finished and covered by automated tests, but not seen working in the real situation named.
**Blocked**: needs the account owner or Google.

Test devices: Android phone CPH2687 (Android 16, 7.4 GB usable memory, Snapdragon 680); iPhone 17 Pro Max and iPad Pro 13-inch simulators (iOS 26.5). No real iPhone was available.

## Reported issues

| # | Issue | Cause | Change | Status |
|---|---|---|---|---|
| 3.1 | Two buttons side by side in Notes | | One Create button that opens New note and New code file above itself; a tap beside it closes it | Verified, both devices |
| 3.2 | Attachments only below the text | Files below the text could only be moved around on their own grid | Hold and drag to any place between two lines, from the grid into the text and back; a line shows where it lands; the page scrolls at its edges; a quick swipe still scrolls; holding still shows the menu | Verified, simulator: picture and PDF |
| 3.3 | Credits without a margin | | Margin like the rest of the page | Verified |
| 3.4 | Capture screen always dark | Fixed colors | Follows the theme | Verified, both devices |
| 3.5 | Code editor freezes at `<title></ti` | Every key queued another pass of coloring over the whole file, and the editor package took over an out-of-date copy of the line from the keyboard | Coloring runs beside the screen's thread and only for the newest text; the package is a corrected copy in `third_party/re_editor` | **Not fixed in this version**, see the correction above |
| 3.6 | Messages too high in Notes | | At the bottom, above the keyboard or toolbar | Verified, both devices |
| 3.7 | Private Space easy to find | It was listed in Tools and Settings | Once set up it is no longer listed: hold Notes in the bottom bar, or Settings → Security. PIN, password or biometrics, recovery code, locks one minute after leaving, or at once if you prefer | Verified, simulator. Biometrics by tests |
| 3.8 | Notification settings and sounds | | Every kind of notification has its explanation, switch and sound, with six new notification sounds and two alarm tones made for the app | Verified on the simulator; the sounds were not heard on the phone |
| 3.9 | Vibration "Off" next to a switch | Two controls for one thing | "Off" removed; who had chosen it now has the switch off | Tests |
| 3.10 | Counts on the filters | They ignored the other filters | Tag and favorite counts follow what is shown | Verified |
| 3.11 | One tag at a time | | Tags menu, several at once, any or all of them | Verified |
| 3.12 | Back from Settings goes to the wrong place | | Back returns to where Settings was opened | Verified |
| 3.13 | Flashcards chart without labels | | Title, days and numbers | Verified |
| 3.14 | Reset icon looked like Undo | | Its own icon | Verified |
| 3.15 | Scanner download tied to others | The first two options share a file, and the state was read off the files | Every option downloads, stops and restarts by itself | Verified, tablet simulator |
| 3.16 | World clock with few cities | | 7,500 cities, found in Arabic or English in either app language | Verified |

## Requirements

| # | Requirement | Status | How it was checked, what is missing |
|---|---|---|---|
| 2 | New name نوتة / Nauta | Verified | App, stores, emails, site, documents. The app id, the database file and old backup formats keep their names on purpose: changing them would cut people off from their data |
| 4 | Sync: first connection, switches | Built | The four choices and account separation are tested with several devices against a local copy of the server. Nobody has signed in to the live project with a real email yet |
| 5 | Downloads: cancel, clean up, detect | Verified | Tablet simulator; one leftover of a paused download on iOS found and fixed |
| 6 | Organizer does not invent | Verified | See [Organizer](#organizer) |
| 7–9 | Three scanner options, Arabic companions, exactly three Whisper options | Verified, partly | Low and Mid ran on the phone or simulator. High needs about 12 GB of memory and was measured on a computer only |
| 10 | Plans and quotas | Built | The limits, changes of plan and expiry are tested on the live database. The products exist in Play Console as drafts. No purchase was made |
| 10 | `WELCOME2027NOTEIT` | Verified on the server | Gives the plan without Google Play and is recorded as a promotion, not as a purchase. A second use is refused |
| 11 | Supabase clean start | Verified | Done on 28 December after a safety copy inside the database |
| 12 | Home-screen widgets | Built | Seen on the iOS simulator. Not placed on an Android home screen |
| 14 | Email codes, templates | Built | The live server accepts the request; the arrival of the email was not seen |
| 15 | Release | Verified, partly | Signed bundle uploaded to Internal testing as a draft. Testers and legal declarations are the owner's |
| 16 | Portfolio and CV | Verified | Online: [Nauta](https://yousef-sayed-hafeez.vercel.app/en/work/nauta), [the old Note It!](https://yousef-sayed-hafeez.vercel.app/en/work/note-it) |
| 17 | LinkedIn post | Verified | Draft only, see [linkedin.md](../../store/linkedin.md) |

## Found on the way

| Found | Fixed |
|---|---|
| Recovery codes for private notes made the app stop in the build of 27 December | Yes, with a test |
| Notifications on iPhone had no buttons at all | Mark done, Snooze and Cancel this alarm work, also with the app closed |
| Snooze did nothing when the app was closed | Yes |
| The daily summary was planned only until the next opening of the app | Planned a week ahead |
| "Extract tasks" in a note saved at once, mixed lines of a checklist and gave them a day from another sentence | Shows what it found first, takes open boxes as written, skips ticked ones, and can be undone. A day no longer passes from one sentence to the next, in recordings too |
| Phones in some places, such as Kuwait, were read as UTC, so reminders came at the wrong hour | Full time-zone data |

## Automated checks

| Check | Result |
|---|---|
| `flutter test` | 546 passed, none skipped |
| `flutter analyze` | No errors or warnings |
| Database access rules | Passed on Postgres; the main ones again on the live project |
| Server functions | 4 tests with 14 steps passed; requests without a sign-in are refused |
| Release bundle | Signature valid, every native library fits 16 KB pages, no secret keys inside |

## Organizer

- Silence, a single dot or noise never reaches the model.
- Every entry must point at words that are in the text. Dates and times are read from those words by code, not by the model.
- With the Low option on the simulator, "Lunch was great today. I need to call Ali tomorrow about the contract. The dentist appointment is on Friday at 5 pm" became a call for tomorrow and an appointment for Friday, 5 PM. Lunch was left out.
- Results per option are in [AI_MODELS.md](../AI_MODELS.md).

## Performance

Typing 1,660 keys of HTML, CSS and JavaScript on the phone, with `<title></ti` eight times:

| | Before | Now |
|---|---|---|
| Processor time | 94.7 s | 4.4 s |
| Still busy after the last key | about 59 s | 0.4 s |
| Text afterwards | Wrong characters in it | Exact |

In a file of 12,900 characters the slowest key takes 13.9 ms and the slowest frame 15.9 ms (measured on a computer). Start-up and memory were last measured on [27 December](VERIFICATION_2026-12-27.md#performance).

## Not verified

- A real purchase, renewal or refund through Google Play
- The sign-in email arriving, and sync between two real devices through the live project
- Widgets on an Android home screen, and the new sounds on the phone
- An alarm after the phone restarts
- The High AI options on a phone
- Anything on a real iPhone. Apple purchases are written but switched off
