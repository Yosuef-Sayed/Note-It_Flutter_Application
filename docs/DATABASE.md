# Database & sync model

## Local (Drift / SQLite) — `lib/data/database/tables.dart`

| Table | Purpose | Synced |
|---|---|---|
| `folders`, `tags` | Organization | ✅ |
| `notes` | Title, Quill Delta body, plain-text projection, tint, flags, `tag_ids` (JSON) | ✅ |
| `note_revisions` | Local edit history (≤30 per note, ≥10 min apart) | — |
| `tasks` | One-off and recurring tasks (`recurrence` JSON), subtasks via `parent_id` | ✅ |
| `task_completions` | Per-occurrence completion of recurring tasks (deterministic ids) | ✅ |
| `attachments` | Metadata of files in private storage (relative paths only) | media add-on only |
| `captures` | Voice-capture processing queue (status machine) | — |
| `sync_outbox` | One coalesced row per changed entity | — |
| `scheduled_notifications` | Mirror of scheduled reminders (rebuildable) | — |
| `model_installs` | Installed/verified model files | — |
| `key_values` | Settings, sync cursors | — |
| `search_index` (FTS5) | Normalized title/body for notes and tasks | — |

Sync columns on synced rows: `id` (UUID), `created_at`, `updated_at`, `deleted_at` (tombstone), `rev` (last seen server revision).

**Migrations:** `schemaVersion` in `app_database.dart`; add `if (from < N)` steps in `onUpgrade`. Never edit a shipped migration.

**Search normalization:** Arabic diacritics/tatweel removed, alef/yaa/taa-marbuta forms unified, Arabic-Indic digits → ASCII; FTS5 `unicode61 remove_diacritics 2`. Queries are built from quoted prefix terms (no FTS syntax injection).

## Sync protocol — `lib/features/synchronization/sync_service.dart`

1. Every local write calls `ChangeTracker.track(entity, id)` (only while signed in). Rows coalesce; edits made while a push is in flight are not lost (dequeue checks `enqueued_at`).
2. **Push** batches of 100 to `push_changes(table, rows)`. The server applies a row only if `base_rev` equals its current `server_rev`, otherwise returns the server row as a conflict.
3. **Conflicts:** different content in notes/tasks → server version kept, local version saved as a "(conflict copy)"; metadata-only → newer `updated_at` wins (re-push with new base); edit vs remote delete → edit survives; local delete vs remote edit → remote edit kept.
4. **Pull** per table: `server_rev > cursor` ordered ascending, pages of 500. Rows with pending local changes are skipped until pushed.
5. Triggers: reconnect, resume, local change (3 s debounce), every 5 min in foreground, manual. Failures back off 15 s → 15 min.

First sign-in queues every existing local row, so data created before having an account is uploaded. Signing out stops sync and keeps local data.
