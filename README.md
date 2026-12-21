# Note It!

**Say it. Note it. Done.** — an offline-first notes, tasks and routines app with an on-device AI voice assistant, optional cloud sync, and full Arabic/English (RTL) support. Built with Flutter for Android and iOS.

- **Local-first.** Everything works without an account or internet: notes, rich text, tasks, routines, reminders, attachments, search, backups.
- **Private AI.** Speak naturally; whisper.cpp transcribes on the device and a local LLM splits your words into separate tasks and notes with dates. Nothing is sent to a server.
- **Optional sync.** Sign in to sync notes, tasks, routines, folders and tags through Supabase. Media sync is a separate, server-verified one-time purchase.
- **Bilingual.** English and Arabic with real RTL layouts, Arabic-aware search, and per-paragraph text direction in mixed-language notes.

## Quick start

```bash
flutter pub get
dart run build_runner build      # Drift database code
flutter run                      # local-only build (sync disabled)
```

To enable cloud sync, create `env/dev.json` (git-ignored) from `env/example.json` and run:

```bash
flutter run --dart-define-from-file=env/dev.json
```

Requirements: Flutter 3.47+ / Dart 3.13+, Android SDK 37 + NDK 30, Xcode 26+ (iOS 16.4+ deployment target). The project uses Swift Package Manager for iOS plugins (no CocoaPods).

## Features

| Area | What's there |
|---|---|
| Notes | Rich text (headings, lists, checklists, quotes), paper tints, pin, favorite, archive, trash, folders, tags, edit history, auto direction for Arabic/English paragraphs |
| Tasks | Priorities, due date + time, reminders, subtasks, lists, tags, "My Day", natural-language quick add ("call mom tomorrow 5pm", «بكرة الساعة ٥») |
| Routines | Daily / weekly (weekdays) / monthly / yearly / custom intervals, end date or count, per-occurrence completion, streaks, 30-day rate |
| Calendar | Month grid with load dots and day agenda including routine occurrences |
| Voice capture | Record → transcribe (whisper.cpp) → organize (llama.cpp) → tasks & notes, resumable queue, notification when done |
| Models | Download manager with device-aware recommendations, compatibility gating, pause/resume, SHA-256 verification |
| Files | Attach any file; previews for images/text/audio, external open for everything else; private storage |
| Reminders | Offline local notifications, exact alarms when allowed, daily summary, Mark done / Snooze actions |
| Portability | `.noteit` full backup/restore, Markdown and CSV export, text/Markdown/CSV import |
| Sync | Outbox-based offline-first sync with conflict copies, tombstones, retries |
| Shortcuts | Android Quick Settings tile + launcher shortcuts; iOS App Intent (Shortcuts, Siri, Action Button) |

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Database & sync model](docs/DATABASE.md)
- [Supabase setup](docs/SUPABASE.md)
- [On-device AI models & compatibility](docs/AI_MODELS.md)
- [Backup format](docs/BACKUP_FORMAT.md)
- [Build, release & store checklist](docs/RELEASE.md)
- [Verification report](docs/VERIFICATION.md)

## Tests

```bash
flutter test                 # unit, repository, sync-safety, AI-contract, localization tests
flutter analyze
python3 -I tool/verify_model_catalog.py lib/features/model_management/model_catalog.dart   # re-checks model sizes/hashes against Hugging Face
```

## License & credits

App code © Yousef Sayed. Third-party: whisper.cpp (MIT), llama.cpp (MIT), Qwen models (Apache-2.0), Whisper models (MIT), Readex Pro & Fraunces fonts (SIL OFL 1.1). Model files are downloaded by users from Hugging Face and are not bundled.
