# Verification report - 2026-12-19

Legend: ✅ verified · 🟡 implemented, not yet verified on device · ⛔ blocked on an external account/decision

## Environment
Flutter 3.47.7 / Dart 3.13.5 · Xcode 27.3 · Android phone CPH2687 (Android 16, 8 GB) over USB · iPhone 17 Pro Max simulator (iOS 26.5).

## Automated
| Check | Result |
|---|---|
| `flutter analyze` | ✅ 0 errors, 0 warnings (style infos only) |
| `flutter test` | ✅ 58 tests pass: recurrence/DST, date resolver (EN/AR), task planner & streaks, repositories (FTS Arabic/English search, trash, tombstones, outbox coalescing, revisions), file sandboxing, organizer output validation, memory policy, localization parity, backup round-trip & zip-traversal rejection, CSV injection guard |
| Model catalog vs Hugging Face | ✅ 12/12 files: exact size + SHA-256 match; pinned URLs resolve |

## Android (real device)
| Feature | Status |
|---|---|
| whisper.cpp + llama.cpp + ffmpeg + SQLite native libs load together | ✅ |
| Debug build, release build (R8), split-ABI release APK installed | ✅ arm64 76.2 MB |
| Onboarding, Today, Notes, Tasks, Calendar navigation | ✅ |
| Note create/edit/autosave/persist in release build | ✅ |
| Capture screen + "download a model first" banner | ✅ (overflow bug found and fixed) |
| Model Management: RAM detection (7.4 GB), recommendation, incompatible models disabled | ✅ |
| Launcher icon, adaptive/monochrome icon, splash | ✅ generated; 🟡 launcher appearance not screenshotted |
| Microphone recording | 🟡 needs the user to grant the microphone permission on the phone |
| Reminders / notifications firing | 🟡 scheduled code path implemented; not observed firing yet |
| Quick Settings tile, launcher shortcuts | 🟡 |
| File attach/preview/export/backup on device | 🟡 (logic covered by tests) |

## iOS (simulator)
| Feature | Status |
|---|---|
| Build (SwiftPM, no CocoaPods) and launch with both AI runtimes linked | ✅ |
| Arabic RTL: mirrored layout, Arabic-Indic dates, mirrored swash/dock | ✅ (bidi bug "!Note It" found and fixed) |
| Quick add "Call mom tomorrow at 5pm" → task "Call mom", tomorrow 5:00 PM with reminder | ✅ |
| App Intent "Start Voice Capture" | 🟡 compiled; not exercised from Shortcuts |

## AI
| Item | Status |
|---|---|
| Model download → verify → install flow | 🟡 implemented; not executed (by request, no models were downloaded during development) |
| Transcription / organization on device | 🟡 pending a model download; contract & validation covered by tests |

## Backend
| Item | Status |
|---|---|
| SQL schema, RLS, `push_changes`, storage policies | 🟡 written (`supabase/migrations`), not applied yet |
| Edge Functions (verify-purchase, delete-account, email-digest) | 🟡 written, not deployed |
| Supabase project creation / auth config / secrets | ⛔ needs the account owner to sign in to the Supabase dashboard |
| Store products, signing, email provider | ⛔ account-owner actions |

## Security review (implemented controls)
RLS forced on every table; ownership pinned by trigger; no DELETE policies; entitlements writable only by service role; media bucket gated by server-verified entitlement; service-role key never in the app; session stored in Keychain/Keystore; HTTPS-only network config; Android backups excluded; path-traversal-safe file storage and backup restore; zip-bomb limits; FTS query escaping; CSV formula-injection guard; LLM output sanitized (control & bidi-override chars) and dates recomputed; notifications marked private on lock screen; release builds silence debug logs; captures store error *types*, never transcript text, in error fields.

---

# Verification report - 2026-12-26 (v2 feature expansion)

App ID is now `com.codejoint.noteit`. Automated: `flutter analyze` clean
(errors/warnings), **99 tests passing** (FSRS scheduling, clock math,
Eisenhower rules, attachment grid layout incl. a 200-move fuzz test,
note export TXT/MD/DOCX, glossary term shield, date resolver, organizer
contract, migrations v1→v2, localization parity incl. plural forms).

## Android - CPH2687, Android 16 (debug, then release APK)

| Feature | Test | Result |
| --- | --- | --- |
| Flashcards | create deck → add formatted card → review (FSRS intervals Again 1 min … Easy 18 d) → grade | ✅ |
| Flashcards | deck creation dialog crash (controller disposed during exit animation) | ✅ fixed, retested |
| Pomodoro | start, leave screen, return (kept running) | ✅ |
| Pomodoro | session finished while the app was restarted → recorded at real end, advanced to break | ✅ (release) |
| Timer | 1-min preset → exact alarm armed → rang on alarm stream, ring screen + notification, Stop | ✅ |
| Counters | create from template, one-handed taps, live 7-day bar, undo | ✅ |
| Calendar | month/week/day/agenda, jump picker (day→month→year), drag task to another day (+undo) | ✅ |
| Quick add | “Dentist tomorrow at 5pm” from a calendar day → saved on the 27th, 17:00 | ✅ (typed date now overrides context) |
| Priority matrix | auto quadrants, drag Delegate → Do first (+undo) | ✅ |
| Attachments | image, PDF, Python file attached to a new note (was broken) | ✅ |
| Attachment grid | long-press drag to another column, corner-handle resize, layout persisted | ✅ |
| Viewers | PDF pages + counter, highlighted code with line numbers | ✅ |
| Export | note → Word .docx via share sheet; file validated (all XML parts parse) | ✅ |
| Tools hub / clock tabs | labels never split mid-word or truncate | ✅ fixed |
| Release APK | installed over debug, data kept, no crash on launch | ✅ |

Not verified on device yet: an alarm ringing with the app swiped away,
video playback, Markdown/PDF/TXT export output files, importing files from
the Notes menu, sync (needs Supabase), purchase flow (needs Play Console).

## iOS - iPhone 17 Pro Max simulator (iOS 26.5)

| Feature | Result |
| --- | --- |
| Builds with alarm/pdfx/video_player SwiftPM packages | ✅ |
| Onboarding: Arabic applies instantly (RTL), dark theme instantly, continue without account | ✅ |
| Product tour after onboarding | ❌ found → fixed (route future awaited); rebuild not re-verified |
| Tools hub, Pomodoro, Calendar in Arabic RTL | ✅ |

iOS limits (by design of the platform): alarms ring only while the app is
alive in the background (a warning notification is shown if it's
force-quit); background audio/fetch are declared for this.
