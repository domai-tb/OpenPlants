# Design

## Context

`PlantEntity` (`lib/pages/plant_collection/plant_collection_item_entity.dart`) has one status-like field: `CareStatus {happy, needsWater, needsFertilizer, needsAttention}`, persisted as a name string in JSON under `plant_collection_v1`. `effectiveCareStatus` derives display/filter status from `careStatus` + care timestamps. Today the only way to retire a plant is `PlantDeletionCoordinator.deletePlant`, which cascades to all plant-owned data.

Consumers that enumerate all plants via `PlantCollectionUsecases.loadPlants()`: care schedule (`care_schedule_usecases.dart:51` builds schedule inputs per plant), notification reconciler (derives reminders purely from schedule tasks, `notification_reconciler.dart:74`), today dashboard datasource (alive count) and grid section (search/filters), room profiles, photo timeline, symptom logger, light assessment, diagnosis, journal/metrics (keyed by plant id, fetched per-plant).

## Goals / Non-Goals

**Goals:**

- Reversible dead marking that applies everywhere plants are enumerated, at one chokepoint per consumer.
- Backward-compatible persistence: pre-change JSON loads as alive with no migration.
- No cascade changes: marking dead touches only the plant record; deletion coordinator untouched.

**Non-Goals:**

- Death date/cause editing, bulk actions, archive/dormancy lifecycle, new `CareStatus` values.
- Hiding dead plants from per-plant pages (journal, metrics, timeline, symptom history) — those are history and stay reachable from the detail page.

## Decisions

### 1. Separate lifecycle fields, not a new `CareStatus.dead`

Add to `PlantEntity`: `DateTime? deadAt` (`null` = alive) plus `bool get isDead => deadAt != null`. Alternative considered: `CareStatus.dead` — rejected because care status is transient/derived (`effectiveCareStatus` would need a top-priority branch, the form's segmented button, every `_getCareStatusColor/Text` switch, and filter chips would all churn, and "revive" would overwrite the plant's real prior care status). `deadAt` alone encodes both state and date in one nullable field; `copyWith(clearDeadAt:)` mirrors the existing `clear*` pattern. JSON key `deadAt` omitted-or-null when alive; `fromJson` treats absent as alive, matching how other optional fields already parse.

Alternative considered: `bool isDead` + `DateTime? deadAt` (two fields that can disagree) and a `PlantLifecycleStatus` enum (YAGNI — only two states exist). Single nullable timestamp wins.

### 2. Mark/unmark in `PlantCollectionUsecases`, reusing the notification sync

`markPlantDead(plant)` / `markPlantAlive(plant)` follow the existing `markAsWatered`/`markAsFertilized` shape: `copyWith` → `repository.updatePlant` → `_syncNotifications()`. Notification cancellation then comes for free: the reconciler derives inputs from schedule tasks, and once dead plants produce no tasks (decision 3), reconciliation cancels their pending notifications. No notification-code changes.

Guards live in the same use-case class — `markAsWatered`/`markAsFertilized` early-return the plant unchanged when `isDead` (detail-page buttons are also disabled), and `SymptomLoggerUsecases` skips its care-status auto-update for dead plants (its `replacePlant` path must not resurrect). `CareScheduleUsecases.completeTask` only runs on tasks dead plants no longer produce, so no guard needed there beyond the watered/fertilized guard it delegates to.

### 3. Exclude dead plants at schedule-input construction, not in the engine

`CareScheduleUsecases.getSchedule()` skips `plant.isDead` when building `PlantScheduleInput`s (one `if (plant.isDead) continue;` in the per-plant loop). The pure `ScheduleEngine` stays plant-state-agnostic and testable. This single exclusion covers built-in, custom-rule, and metric-alert tasks, and transitively notifications. `getComputedRules(plantId)` / `getTaskHistory(plantId)` keep working for dead plants (detail page history/rules sections).

### 4. Dashboard exclusion at the grid/usecase layer, opt-in toggle

`PlantGridSection._load()` and `TodayDashboardDataSource.fetchDashboardData()` filter `!isDead` by default; a "show dead plants" toggle (local widget state, not persisted — ponytail: no settings key) re-includes them, rendered with a dead badge/greyed style instead of the care-status dot (dead has no care status). `filterByCareStatus`/`searchPlants` in `PlantCollectionUsecases` keep returning all plants (other callers like room profiles and pickers may want history); filtering is a presentation concern at the dashboard. Alive-only count means all-dead collections hit the existing onboarding empty state — acceptable because the show-dead toggle must remain visible in that state (spec scenario).

### 5. Detail page is the only entry point

Overflow menu gains "Mark as dead" (alive) / "Mark as alive" (dead), both via the existing `ConfirmDialog` pattern used for delete; mark-alive needs no confirm (freely reversible, low harm) — actually keep symmetry simple: confirm dead (stops reminders, easy to fat-finger), no confirm on revive. The form page's care-status segmented button is unchanged: dead is not a care status, and editing a dead plant must not clear `deadAt` implicitly (form `copyWith` never touches `deadAt`, so it is preserved by construction). Care action buttons disabled when dead; a dead banner shows `deadAt` date.

### 6. Localization

New keys (`markPlantDead`, `markPlantDeadConfirm`, `markPlantAlive`, `deadPlant`/`plantDeadAt(date)`, `showDeadPlants`) in `assets/l10n/l10n_en.arb`, then `fvm flutter gen-l10n`; add de/es translations in the same commit per repo convention.

## Risks / Trade-offs

- [A caller enumerating `loadPlants()` forgets to exclude dead plants] → Mitigation: enumerated consumers audited in Context; per-plant history consumers intentionally keep dead plants. Tasks.md includes an audit step re-grepping `loadPlants` callers.
- [User marks plant dead by accident and misses reminders] → Mitigation: confirmation dialog; reversible in two taps; dead plants discoverable via show-dead opt-in.
- [`effectiveCareStatus` still computes needsWater for a never-watered dead plant] → Mitigation: dead plants never reach care-status UI except the opt-in grid, which shows dead styling instead of the care dot; detail page shows dead banner, not care status.
- [Old app version reading new JSON] → Mitigation: unknown keys are ignored by `PlantEntity.fromJson` (it reads named keys only); downgrade loses dead state but no data corruption. Acceptable, same as prior field additions (`roomId`).

## Migration Plan

No migration: absent `deadAt` ⇒ alive. Rollback = revert code; stored `deadAt` values are ignored by the old parser.

## Open Questions

- None blocking. Deliberately deferred: death-date editing and cause-of-death (use journal/notes) — revisit only if users ask.
