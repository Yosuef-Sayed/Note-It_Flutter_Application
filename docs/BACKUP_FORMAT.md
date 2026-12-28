# `.nauta` backup format (version 2)

A standard ZIP archive:

```
manifest.json      {"format":"nauta-backup","version":2,"createdAt":ISO-8601,"app":{…},"counts":{…}}
data.json          one list per kind of data (below), plus "preferences"
files/<attachmentId>/<sanitized original name>
recordings/<file>
```

`data.json` keys: `folders`, `tags`, `notes`, `noteHistory`, `tasks`, `completions`, `decks`, `cards`, `cardReviews`, `counters`, `counterEvents`, `alarms`, `focusSessions`, `glossary`, `attachments`, `recordings`, `preferences`, and `vault` if there is a private space.

- Field names are the database columns in camelCase, read from the schema itself (`TableSnapshot`), so a new column is backed up without extra code. A test fails if a new table is neither backed up nor listed as device-only.
- Timestamps are ISO-8601 UTC; dates are `yyyy-MM-dd`; ids are UUIDs.
- `notes[].body` is a Quill Delta JSON string; `plainText` is always present so the content is readable without the app.
- `tasks[].recurrence` is the rule object (`freq`, `start`, `interval`, `weekdays`, `until`, `count`).
- `attachments[]` include the original `fileName`, `mimeType`, `sizeBytes`, `sha256`, layout, and archive `path`.
- Locked notes and their files stay encrypted. `vault` holds what the recovery code needs to open them: `v`, `id`, `recoverySalt` and `recovery` (the key, encrypted by the code). Without the code they can be restored but not read.
- Tables in a note are `{"insert": {"table": "<JSON>"}}` in the Delta body, where the JSON is a list of rows of cell texts.
- Files that are only in the cloud, not on this device, are not in the backup.
- Left out on purpose: sync revisions and queue, scheduled notifications, running timers, installed AI models, and account state. They describe a device, not the user's data.

**Restore** merges and never deletes:

- Rows with a UUID: the newer `updatedAt` wins; something deleted on the device comes back.
- Rows numbered per device (alarms, history, counter events, focus sessions, glossary) are added only if the same entry isn't there yet, so restoring twice changes nothing.
- Preferences fill gaps only.
- Version 1 files restore too. Files from a newer version are refused with a message.

**Safety limits**: ≤ 50 000 entries, ≤ 8 GiB uncompressed, `data.json` ≤ 256 MiB. Entry names with `..`, absolute paths or NUL are rejected. Every value must fit its column (type, range, id shape); attachment hashes are verified.

## One note with its files

Exporting a note as PDF gives one PDF. Pictures are shown in it and other files are embedded, under their own names; only when those are bigger than 48 MB together does a ZIP hold them next to the PDF. Word, Markdown and text with attachments give a ZIP with the document and the original files in `attachments/`. **To another device** adds `note.json`, from which the app rebuilds the note, with files in the same places, under new ids.

Files written under the app's earlier name (`.noteit`, `noteit-backup`, `noteit-note`) are read the same way.

## Other exports

- **All notes**: ZIP of Markdown files with front matter; code notes as source files; a folder per note that has attachments.
- **Tasks**: UTF-8 CSV (BOM, RFC 4180, formula-injection guarded).
