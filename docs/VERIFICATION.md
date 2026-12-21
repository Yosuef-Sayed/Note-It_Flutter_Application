# Verification report — 2026-12-19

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
