# Proposal

## Why

A plant that dies today can only be removed by permanent deletion, which destroys its photos, journal, symptoms, metrics, and care history. Users still want that history kept, but dead plants must stop generating care tasks, reminders, and dashboard noise — with a way to undo a mistaken marking.

## What Changes

- Add a persistent dead/alive lifecycle state to a plant, orthogonal to its transient care status (`happy` / `needsWater` / `needsFertilizer` / `needsAttention`), recording when the plant was marked dead.
- Add "Mark as dead" on the plant detail page behind a confirmation dialog. Marking dead is non-destructive: the plant record, photos, journal, symptoms, metrics, diagnoses, and history are all retained, and permanent deletion remains available from a dead plant's detail page.
- Add "Mark as alive" (undo) on a dead plant's detail page, clearing the dead state so care resumes without re-adding the plant.
- Exclude dead plants by default from the dashboard collection (search, care-status and room filters), care schedule task generation, notifications, and alive-plant counts. Provide an explicit opt-in to show dead plants in the dashboard so they remain reachable and reviewable.
- Block care actions (mark watered/fertilized, task completion side effects, symptom-driven status auto-update) from mutating a dead plant, and cancel its pending notifications when it is marked dead via the existing notification sync.
- Plants persisted before this change (no dead fields in stored JSON) load as alive. No data migration step is required.
- Out of scope (explicitly skipped): death date picker (marking time is used), cause-of-death picker or note (existing notes/journal can record it), bulk marking, and a general archive/dormancy lifecycle.

## Capabilities

### New Capabilities

- None. Dead/alive is a lifecycle dimension of the existing plant inventory, not a standalone system.

### Modified Capabilities

- `plant-inventory`: plant gains dead/alive lifecycle state with mark-dead / mark-alive behavior and backward-compatible persistence.
- `care-schedule-engine`: dead plants generate no care tasks (built-in, custom-rule, or metric-alert).
- `local-care-notifications`: marking a plant dead cancels its pending reminders; no reminders are scheduled for dead plants; marking alive resumes reconciliation.
- `unified-dashboard`: dashboard grid, search, filters, and counts exclude dead plants by default, with an explicit opt-in to show them.

## Impact

- Entity/serialization: `lib/pages/plant_collection/plant_collection_item_entity.dart` (`PlantEntity` fields, `copyWith`, `toJson`/`fromJson` with absent-field defaults).
- Use cases: `lib/pages/plant_collection/plant_collection_usecases.dart` (`markPlantDead` / `markPlantAlive`, guards in `markAsWatered`/`markAsFertilized`, notification sync), `lib/pages/care_schedule/care_schedule_usecases.dart` (dead plants excluded from schedule inputs), `lib/pages/today_dashboard/today_dashboard_datasource.dart` (alive-only count).
- UI: `lib/pages/plant_collection/plant_collection_detail_page.dart` (mark-dead/mark-alive actions, dead badge/date, disabled care actions, delete still available), `lib/pages/today_dashboard/plant_grid_section.dart` and `today_dashboard_page.dart` (default exclusion + show-dead opt-in, dead styling when shown).
- Localization: new keys in `assets/l10n/l10n_en.arb` (template), regenerated with `fvm flutter gen-l10n`; German/Spanish arb files updated to match repo convention for new keys.
- No new dependencies, no schema/storage-key change (`plant_collection_v1` JSON gains optional fields), no changes to the deletion coordinator or other plant-owned data stores.
