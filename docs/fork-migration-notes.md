# OpenWA fork migration notes

This document supplements the [upstream migration guide](14-migration-guide.md) with migrations specific to this fork. Keep fork-only migration guidance here so upstream edits to the shared guide can merge normally.

### Known Upgrade Hazards

| Release  | Change                                                                                                                                            | Action                                                                                                                  |
| -------- | ------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| `0.40.0` | Data-DB migration `AddMediaTemplateFields1790770000000` adds `type` and nullable `mediaUrl` to `templates`. Existing templates default to `text`. | Back up the database before reverting. The revert drops both columns, so image templates lose their type and media URL. |

## Maintenance

Document each fork-specific migration in the table above, including its rollback or backup requirements.
