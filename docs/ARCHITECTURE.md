# Architecture

Clean Architecture with a feature-first presentation layer. MVC lives inside the presentation layer: **Model** = domain entities, **View** = widgets, **Controller** = `GetxController`.

```
lib/
├── main.dart, app.dart, bootstrap.dart   startup (2 phases), lifecycle, GetMaterialApp
├── core/
│   ├── di/              GetIt service locator (repositories, platform services)
│   ├── localization/    GetX translations (en, ar) + helpers
│   ├── services/        settings (reactive), file storage (sandboxed paths)
│   ├── theme/           "Ink & Margin" design tokens, ThemeData, ThemeExtension
│   ├── utils/           formatting, Arabic-aware text normalization
│   └── widgets/         design-system components (paper, cards, empty states…)
├── domain/
│   ├── entities/        Note, TaskItem, RecurrenceRule, LocalDate, VoiceCapture…
│   ├── repositories/    repository interfaces (dependency inversion)
│   └── services/        pure logic: TaskPlanner, DateResolver, OrganizerValidator
├── data/
│   ├── database/        Drift schema, migrations, FTS5 search index
│   └── repositories/    implementations + ChangeTracker (sync outbox)
├── features/            presentation + feature services, one folder per feature
│   ├── dashboard/ notes/ tasks/ recurring_tasks/ calendar/ search/
│   ├── voice_recording/ (recorder, resumable capture pipeline, UI)
│   ├── ai_assistant/    (Whisper transcriber, llama organizer, note AI tools)
│   ├── model_management/ (catalog, device profile, downloads, UI)
│   ├── notifications/ attachments/ data_portability/ synchronization/
│   ├── authentication/ purchases/ settings/ onboarding/ organization/ shell/
│   └── shared/          app-wide reactive stores (TaskStore, OrganizationStore)
└── routes/              named routes + pages
```

## Key decisions

- **GetX** for state, routing and i18n; **GetIt** for data-layer singletons so controllers stay testable (register fakes in `sl`).
- **Drift (SQLite)** with WAL, indexes, FTS5. Repositories return immutable domain entities; Drift rows never leak into the UI.
- **Floating dates.** Tasks store a calendar date + optional wall-clock minute. All date math is UTC-based (`LocalDate`), so DST can't shift days; reminders are rebuilt on timezone change.
- **Recurring tasks** are one row + a rule; completions are separate rows keyed by occurrence date with deterministic UUIDv5 ids (offline completions on two devices merge instead of conflicting).
- **Trash vs tombstones.** `trashed_at` is the user-visible, restorable trash. `deleted_at` is the sync tombstone for permanent deletes.
- **AI never computes dates.** The LLM is grammar-constrained to a JSON schema and must quote the phrase it used for a date; the app checks the phrase is in the transcript and computes the date deterministically (`DateResolver`). Malformed output falls back to a note — never lost.
- **Resumable pipeline.** Captures are persisted at every step; a killed app resumes on next launch. Created entries are inserted in one transaction (no partial/duplicate results).
- **Memory safety.** Models are gated by estimated peak RAM vs. a platform budget, then re-checked against *live* available memory before each load. Whisper is released before the LLM loads.
- **Isolates.** whisper_ggml runs inference in `Isolate.run`; llamadart runs a worker isolate; hashing multi-GB files runs in `Isolate.run`.

## Startup

`bootstrap()` (awaited): database, settings, stores, notification routing. `bootstrapDeferred()` (after first frame): downloader, recorder recovery (WAV header repair), sync, purchases, capture queue, reminder rebuild, shortcuts.
