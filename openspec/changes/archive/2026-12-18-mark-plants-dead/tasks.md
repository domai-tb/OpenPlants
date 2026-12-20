# Tasks

## 1. Entity and persistence

- [x] 1.1 Add `deadAt` + `isDead` getter + `copyWith(clearDeadAt:)` to `PlantEntity`, serialize `deadAt` in `toJson`, parse absent/null as alive in `fromJson` (`lib/pages/plant_collection/plant_collection_item_entity.dart`) — verify: new/updated unit test (e.g. `test/plant_collection_entity_test.dart`) covers JSON round-trip for alive, dead, and legacy JSON without the key, and passes via `fvm flutter test <file>`
- [x] 1.2 Confirm no other `PlantEntity` constructor/copyWith call sites need changes (form page must preserve `deadAt` untouched) — verify: `fvm flutter analyze` reports no errors in `plant_collection_form_page.dart`

## 2. Use-case behavior

- [x] 2.1 Add `markPlantDead` / `markPlantAlive` to `PlantCollectionUsecases` (copyWith → `repository.updatePlant` → existing `_syncNotifications()`), and guard `markAsWatered`/`markAsFertilized` to return a dead plant unchanged — verify: unit test with fake repository asserts dead timestamp set/cleared, timestamps untouched for dead plants, and notification-sync callback invoked
- [x] 2.2 Skip dead plants in `CareScheduleUsecases.getSchedule()` input building; keep `getTaskHistory`/`getComputedRules` working for dead plants — verify: `test/care_schedule_usecases_test.dart` gains a case asserting zero tasks for a dead plant with enabled rules and tasks for an alive control plant
- [x] 2.3 Guard `SymptomLoggerUsecases` care-status auto-update so it never mutates a dead plant — verify: unit test asserts dead plant unchanged after a severe symptom save
- [x] 2.4 Re-audit remaining `loadPlants()` callers (room profiles, photo timeline, journal, metrics, light assessment, diagnosis, more page counts) and change only any that enumerate plants for display/counts, per design decision 4 — verify: grep list from the audit is recorded in the PR/commit notes with a keep-or-change decision per caller

## 3. UI and localization

- [x] 3.1 Add l10n keys (`markPlantDead`, `markPlantDeadConfirm`, `markPlantAlive`, dead badge/dead-at label, `showDeadPlants`) to `assets/l10n/l10n_en.arb` + de/es, run `fvm flutter gen-l10n` — verify: generated `lib/l10n/` compiles under `fvm flutter analyze`
- [x] 3.2 Detail page: "Mark as dead" (confirm dialog) / "Mark as alive" overflow actions, dead banner with date, care-action buttons disabled when dead, delete unchanged — verify: widget test or manual run shows banners/actions toggling and cancel leaves plant unchanged
- [x] 3.3 Dashboard: exclude dead plants in `PlantGridSection` and alive-only count in `TodayDashboardDataSource`, plus non-persisted "show dead plants" toggle with dead styling and empty-state reachability — verify: widget/unit test asserts dead plant hidden by default, visible with toggle, and all-dead collection shows empty state with toggle reachable

## 4. Integration verification

- [x] 4.1 Run `fvm flutter analyze` and full `fvm flutter test` — verify: zero analyzer errors, all tests pass
- [ ] 4.2 Manual smoke on device/emulator: mark a plant with pending reminders dead → reminders cancelled and plant gone from schedule/grid; revive → tasks/reminders resume; delete dead plant → related data removed — verify: observed schedule, notification list, and grid before/after each step

## 5. Revised dead-plant UX (user-requested changes)

- [x] 5.1 Mark as dead redirects to My Plants; red skull "Dead" button takes delete's place on detail page; "Alive?!" (sprout icon) replaces delete slot for dead plants — verify: widget test confirms pop-to-dashboard after confirm and Alive?! menu label
- [x] 5.2 Move permanent deletion to the edit page (detail page delete removed) — verify: form-page widget test shows Delete in edit mode only; detail overflow has no delete
- [x] 5.3 Replace show-dead toggle with Dead Plants dead-only view; grey-filtered photo + skull overlay on dead thumbnails — verify: grid widget test shows only dead (+skull) in Dead Plants view, only alive by default
- [x] 5.4 Dead plant detail is read-only: hide/disable edit, symptom, diagnose, journal, metrics, rules, add-photo, light-assessment, mark-resolved; hide care-status row — verify: detail widget test asserts actions absent/disabled and no "Care Status"
- [x] 5.5 Update delta + main specs (plant-inventory, unified-dashboard) to match — verify: `openspec validate mark-plants-dead` passes

## Workflow follow-up

- Archive the change (`openspec archive mark-plants-dead`) after review requirements are satisfied.
- Verify the archived delta specs merged into `openspec/specs/plant-inventory/`, `care-schedule-engine/`, `local-care-notifications/`, and `unified-dashboard/`.
