# Architecture

Clean Architecture with one folder per feature. MVC lives in the presentation layer: **Model** = domain entities, **View** = widgets, **Controller** = `GetxController`.

```
lib/
├── main.dart, app.dart, bootstrap.dart   startup in two steps, lifecycle, GetMaterialApp
├── core/
│   ├── di/              GetIt: repositories and platform services
│   ├── localization/    English and Arabic, always with the same keys
│   ├── security/        the vault's encryption
│   ├── services/        settings, file storage inside the app's own folder
│   ├── theme/           colours, type, card styles
│   ├── utils/           formatting, Arabic-aware text matching
│   └── widgets/         the design system: paper, cards, drawings, pickers, the mark
├── domain/
│   ├── entities/        Note, TaskItem, RecurrenceRule, LocalDate, VoiceCapture …
│   ├── repositories/    interfaces
│   └── services/        rules without a screen: dates in words, checks on AI answers, planning
├── data/
│   ├── database/        Drift tables, migrations, full-text search
│   └── repositories/    implementations and the list of changes to sync
├── features/
│   ├── dashboard/ notes/ tasks/ recurring_tasks/ calendar/ search/ organization/
│   ├── flashcards/ counters/ clock/ (clock, alarms, timer, stopwatch, pomodoro)
│   ├── voice_recording/     recorder and the resumable steps after it
│   ├── scanner/             page scanning and reading
│   ├── ai_assistant/        speech, organizer, writing tools
│   ├── model_management/    catalog, what a phone can carry, downloads
│   ├── privacy/             locked notes, PIN/password/pattern/biometrics
│   ├── authentication/ synchronization/ plans/
│   ├── home_widgets/        what the home-screen widgets may show
│   ├── notifications/ attachments/ data_portability/
│   └── settings/ onboarding/ shell/ shared/
└── routes/
```

Native code: `android/app/src/main/kotlin` (widgets, Quick Settings tile, memory facts), `ios/Runner`, `ios/NoteItWidgets` (WidgetKit), `ios/Shared` (what app and widgets share).

## Key decisions

- **GetX** for state, routes and translations; **GetIt** for data-layer singletons, so that tests can put fakes in their place.
- **Drift (SQLite)** with WAL, indexes and FTS5. Repositories hand out immutable entities; lists get previews, never whole notes.
- **Dates float.** A task has a calendar day and maybe a minute of that day. All date arithmetic is in UTC (`LocalDate`), so daylight saving can't move a day. Reminders are set again when the time zone changes.
- **Repeating tasks** are one row and a rule. Which days are done is kept separately, with ids that come out the same on every device.
- **Trash is not deletion.** `trashed_at` is what the person sees and can undo; `deleted_at` tells other devices that something is gone for good.
- **The AI extracts, the app decides.** Before a model is asked, `TranscriptGate` rejects recordings with nothing in them. The model may only answer in a fixed JSON form and must quote what each item is based on. `OrganizerValidator` throws out whatever isn't in the transcript, and dates and times are worked out from the quoted words by the app itself (`WhenParser`), never by the model.
- **Nothing is lost half-way.** Every step of a recording is saved. A killed app goes on at the next start, and what a recording creates is written in one transaction.
- **Memory first.** Which models a phone is offered depends on what they need at their peak, checked again against free memory before each load. Never two at once.
- **Locked notes are encrypted**, not hidden. See [DATABASE.md](DATABASE.md#locked-notes).
- **The server decides about plans.** The app shows what the server says and never stores a "paid" switch of its own. See [SUPABASE.md](SUPABASE.md).
- **Widgets read a small file** the app writes for them. Locked notes never get into it, and with "Show content" off neither does anything else.

## Startup

`bootstrap()` runs before the first picture: database, settings, stores. `bootstrapDeferred()` runs after it: downloads, unfinished recordings, sync, plans, reminders, shortcuts, widgets. Models are loaded only when used.

## Design

The mark is the Arabic letter **ن** (noon, as in *note*), written with a broad pen, with a square note falling into its bowl. Iris `#5B4CF0` and sun yellow `#FFC83D` on cool paper; headings in Kufam, text in Readex Pro, both drawn for Arabic and Latin together. Icons, splash and store pictures come from the same painter as the app: `sh tool/make_icons.sh`.
