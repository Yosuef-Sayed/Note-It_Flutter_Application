# نوتة (Nauta)

**Say it once. It's noted.** An offline-first notes, tasks and routines app with an on-device AI voice assistant, optional cloud sync, and full Arabic/English (RTL) support. Built with Flutter for Android and iOS. The app is called نوتة in every language; code, files and links use Nauta. It is the successor of my first app, Note It!.

- **Works offline.** Notes, tasks, routines, flashcards, reminders, files, search and backups need no account and no internet.
- **AI on the phone.** Speak naturally and get separate tasks, events and notes with the right dates; scan a page and get an editable note. No recording, page or text is sent to an AI service.
- **Made for Arabic and English.** Right-to-left throughout, Egyptian Arabic in voice notes and dates («كمان ٣ أيام»), both languages in one note.
- **Private notes** are really encrypted, with a PIN, password, pattern or fingerprint.
- **Sync if you want it.** Free for text; the paid plans add files and more space.

## Quick start

```bash
flutter pub get
dart run build_runner build      # Drift database code
flutter run                      # local-only build (sync disabled)
```

For cloud sync, create `env/local.json` (git-ignored) from `env/example.json` and run:

```bash
flutter run --dart-define-from-file=env/local.json
```

Requirements: Flutter 3.47+ / Dart 3.13+, Android SDK 37 + NDK 30, Xcode 26+ (iOS 16.4+ deployment target). The project uses Swift Package Manager for iOS plugins (no CocoaPods).

## Features

| Area | What's there |
|---|---|
| Notes | Rich text, tables, checklists, files between the lines, notebook lines, edit history, colours and textured card edges, folders and tags, drag to reorder |
| Code notes | Highlighting, line numbers, search and replace, a bar of code keys |
| Private notes | Encrypted single notes or whole folders, hidden from search, widgets and notifications |
| Tasks | Priorities and an Eisenhower matrix, subtasks, events, deadlines, repeating tasks with streaks, quick add in both languages |
| Calendar | Month, week, day and agenda, drag to another day |
| Voice | Record → transcribe (whisper.cpp) → check the text → organize (llama.cpp); goes on after an interruption |
| Scanner | Finds the page, straightens and cleans it, reads print and handwriting into a note or into tasks |
| Study | Flashcards with FSRS spaced repetition, a pomodoro clock, counters |
| Clock | World clock, alarms, timer, stopwatch |
| Home screen | Five widgets on Android and iOS, Quick Settings tile, shortcuts, Siri |
| Your data | Full backups, Markdown, PDF, Word, text and CSV |
| Account | Sign-in with an email code, sync for several devices, plans through Google Play, promo codes |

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
flutter test                              # rules, database, sync between devices, screens in both languages
sh supabase/tests/run.sh                  # the server's tables and access rules (needs Postgres)
sh supabase/tests/functions.sh            # the server functions (needs Deno)
python3 tool/verify_model_catalog.py      # sizes and hashes of the models on Hugging Face
```

## License & credits

City names of the world clock: [GeoNames](https://www.geonames.org) (CC BY 4.0). App code © Yousef Sayed. Third-party: whisper.cpp (MIT), llama.cpp (MIT), Qwen models (Apache-2.0), Whisper models (MIT), Readex Pro and Kufam fonts (SIL OFL 1.1). Model files are downloaded by users from Hugging Face and are not bundled.
