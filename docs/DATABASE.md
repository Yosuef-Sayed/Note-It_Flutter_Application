# Database & sync model

## Local (Drift / SQLite) - `lib/data/database/tables.dart`

| Table | Purpose | Synced |
|---|---|---|
| `folders`, `tags` | Organization | ✅ |
| `notes` | Title, Quill Delta body, plain text, look, lock, `tag_ids` | ✅ |
| `note_revisions` | Edit history (up to 30 per note) | – |
| `tasks` | Tasks, events and subtasks: day, time, deadline, reminder, `recurrence` rule | ✅ |
| `task_completions` | Which days of a repeating task are done (the same id on every device) | ✅ |
| `decks`, `cards`, `card_reviews` | Flashcards and every answer given (FSRS) | ✅ |
| `counters` | Counters; `counter_events` is their history on this device | ✅ |
| `attachments` | Name, type, size, hash and place of a file | ✅, the file itself with a plan |
| `captures` | Recordings and how far their processing is | – |
| `alarms`, `pomodoro_sessions`, `glossary_entries` | Clock and glossary | – |
| `sync_outbox` | One row per changed item, waiting to be sent | – |
| `scheduled_notifications`, `model_installs`, `key_values` | Reminders set on this device, installed models, settings | – |
| `search_index` (FTS5) | Normalized text of notes and tasks. Locked notes are never in it | – |

Sync columns on synced rows: `id` (UUID), `created_at`, `updated_at`, `deleted_at` (tombstone), `rev` (last seen server revision).

**Migrations:** `schemaVersion` in `app_database.dart`; add `if (from < N)` steps in `onUpgrade`. Never edit a shipped migration. Version 4 added `notes.remind_at`. The database file is still called `note_it`, from before the app was renamed: renaming it would lose people's notes.

**Search normalization:** Arabic diacritics/tatweel removed, alef/yaa/taa-marbuta forms unified, Arabic-Indic digits → ASCII; FTS5 `unicode61 remove_diacritics 2`. Queries are built from quoted prefix terms (no FTS syntax injection).

## Locked notes

The title and text of a locked note are stored encrypted (AES-256-GCM, [vault_crypto.dart](../lib/core/security/vault_crypto.dart)), and so are its files, history and synced copy. The key is random and itself stored encrypted: by the chosen PIN, password or pattern through Argon2id together with a secret in the system's keystore, or by the device lock. A recovery code opens it on another phone. Neither the server nor a backup holds anything that opens the notes without that code.

## Sync protocol

Code: [sync_engine.dart](../lib/features/synchronization/sync_engine.dart) (what happens), [cloud_api.dart](../lib/features/synchronization/cloud_api.dart) (how it is asked), [file_sync.dart](../lib/features/synchronization/file_sync.dart) (files), [sync_service.dart](../lib/features/synchronization/sync_service.dart) (when).

1. Every change is saved on the device first, together with a row in `sync_outbox`. A second change to the same item reuses its row.
2. **Send:** changes go to `push_changes` with the version they are based on. Sending the same change twice does nothing the second time.
3. **If someone else was faster**, the server answers with its version. Different text: theirs stays and ours is kept as a "(conflict copy)". Only labels or marks differ: the newer one wins. Edited here, deleted there: the edit survives.
4. **Fetch:** the app asks for everything after the last number it has seen. The server numbers the changes of an account in the order they became visible, so none can be skipped.
5. Deleted items stay on the server as empty rows, so that other devices hear about them.
6. It runs after a change, when the connection returns, when the app is opened, and on request. After a failure it waits longer each time. The app stays usable throughout.

The first sign-in sends everything that is already on the device. Signing out stops sync and leaves the data where it is.
