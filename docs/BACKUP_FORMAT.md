# `.noteit` backup format (version 1)

A standard ZIP archive:

```
manifest.json      {"format":"noteit-backup","version":1,"createdAt":ISO-8601,"app":{…},"counts":{…}}
data.json          {"folders":[…],"tags":[…],"notes":[…],"tasks":[…],"completions":[…],"attachments":[…]}
files/<attachmentId>/<sanitized original name>
```

- Timestamps are ISO-8601 UTC; dates are `yyyy-MM-dd`; ids are UUIDs.
- `notes[].body` is a Quill Delta JSON string; `plainText` is always present so the content is readable without Note It!.
- `tasks[].recurrence` is the rule object (`freq`, `start`, `interval`, `weekdays`, `until`, `count`).
- `attachments[]` include the original `fileName`, `mimeType`, `sizeBytes`, `sha256` and archive `path`.

**Restore** merges by id: newer `updatedAt` wins, nothing local is deleted, restoring twice is idempotent. Safety limits: ≤ 50 000 entries, ≤ 8 GiB uncompressed, `data.json` ≤ 256 MiB, entry names with `..`, absolute paths or NUL are rejected, every field is type- and length-checked, attachment hashes are verified.

Other exports: Notes → ZIP of Markdown files with front-matter; Tasks → UTF-8 CSV (BOM, RFC 4180, formula-injection guarded).
