# OpenWA fork migration notes

This document supplements the [upstream migration guide](14-migration-guide.md) with migrations specific to this fork. Keep fork-only migration guidance here so upstream edits to the shared guide can merge normally.

## 0.40.0: image templates

The data database migration `AddMediaTemplateFields1790770000000` adds the `type` and nullable `mediaUrl` columns to `templates`. Existing templates default to `text`.

Back up the database before reverting this migration. Reverting drops both columns, so image templates lose their type and media URL.
