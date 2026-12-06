## Context

See `proposal.md` for motivation and the delta specs for required behavior. Relevant current state:

- `NotificationReconciler.reconcileCurrentState` builds reminder inputs from the computed schedule. Line 90 skips non-built-in tasks without an enabled reminder, but built-in tasks always produce an input. Built-in tasks with a rule use the rule's time and weekdays only when `reminderEnabled` is true; otherwise they fall back to `09:00` and the default weekday list. `ruleId` is the rule's id when a rule exists, otherwise the task-type name.
- `NotificationUsecases.initialize` passes `'@drawable/ic_launcher_monochrome'` to `AndroidInitializationSettings`. `ic_launcher_monochrome.png` exists in every density bucket and is referenced by the adaptive icon XML.
- `speciesCarePresets` sets `reminderEnabled: true` on every generated rule. The `species-care-presets` spec already requires `false`, and `test/species_care_presets_test.dart:165` currently asserts `true`.
- `SettingsController.load` catches every decode error and returns a controller with `const Settings()`. `Settings.fromJson` uses untyped `??` fallbacks, so a wrong field type throws instead of falling back per field.
- `SymptomLoggerPage._onCaptured` writes `{documents}/symptom_photos/{millis}.jpg` and stores the path in the form and the draft. Nothing deletes these files: `SymptomLoggerRepository.deleteEntry` and `deleteEntriesForPlant` only touch metadata, and `PlantDataCleanup` reaches them through those same methods. `PlantJournalRepository.deleteEntry` already implements the delete-with-metadata pattern.
- `LocalCollectionCodec.load` decodes and validates the entire JSON collection on every call; `add`/`update`/`delete` call `load` internally, so a single record write decodes and re-encodes the whole collection. `CareScheduleUsecases.getSchedule` loads all completions on every dashboard load and notification reconcile.
- `ImagePreprocessor.preprocess` decodes, bakes EXIF, resizes, and fills a tensor with no isolate hop. `PlantPhotoTimelineDataSource.savePhotoFile` decodes and JPEG-encodes inline. `CameraEstimationService` computes average brightness from camera planes inline.

## Goals / Non-Goals

**Goals:**

- Every fix is verifiable by an existing or new unit/widget test without a physical device, except the Android API-level notification check.
- No stored record schema changes; existing stored data keeps loading.
- No new dependencies.

**Non-Goals:**

- Moving storage off SharedPreferences or introducing a database.
- Adding a settings-repair UI, a corrupt-data export, or a user-visible error screen.
- Changing the care-schedule algorithm, retention of user-authored records, or notification content.
- Adding a discard-draft UI to the symptom form.

## Decisions

### 1. Gate built-in reminders on the rule's `reminderEnabled`

In `reconcileCurrentState`, after looking up the rule for a built-in task, skip the task when `rule != null && !rule.reminderEnabled`. Built-in tasks with no rule keep the default reminder, preserving the existing behavior and the `notification_reconciler_test.dart:136` case.

Stale-notification cleanup already works: `reconcileAll` cancels every tracked notification whose id is not in the new input set, so a built-in reminder that becomes disabled is canceled without extra code.

Alternative considered: treat "no rule" as reminder disabled. Rejected because it removes reminders that users get today for default tasks and contradicts the existing test.

### 2. Use the bare drawable name for notification initialization

Pass `'ic_launcher_monochrome'` instead of `'@drawable/ic_launcher_monochrome'`. AOSP resolves a bare name against the drawable type on API 26 and later; the `@drawable/` prefix is only accepted from API 28. Keep the PNG untouched and keep it referenced from the adaptive icon XML so resource shrinking retains it.

Alternative considered: add a dedicated small monochrome drawable. Rejected: more assets for the same result.

### 3. Presets ship with reminders disabled

Let `speciesCarePresets` inherit the entity's `reminderEnabled: false` default and update the test assertion. Nothing else changes: `reminderTime` and `reminderDays` are already null, and the reconciler now honors the flag per decision 1.

### 4. Decode settings per field and report a classified failure

- Rewrite `Settings.fromJson` to read each field with an explicit type check (`is bool`, `is String`, enum name match) and fall back per field. A single wrong value no longer discards the rest.
- `SettingsController.load` wraps `jsonDecode` and top-level shape validation; on failure it records a `CollectionDecodeFailure(collection: 'app_settings_json_v1')` in a new `loadFailure` field and logs it with `debugPrint`. It never writes during load, so the raw value is preserved until the user changes a setting.
- `update` keeps writing a complete valid object, which satisfies the "explicit change replaces corrupt value" scenario.

Alternative considered: field-by-field recovery from the raw JSON map and re-writing it. Rejected: writing during startup risks overwriting data the user cannot see.

### 5. Delete symptom photo files in the repository

Mirror `PlantJournalRepository`:

- `SymptomLoggerRepository.deleteEntry` loads the entry, deletes the record, then deletes `photoPath` best-effort.
- `deleteEntriesForPlant` loads all relevant paths, removes the entry and draft metadata, then deletes their photos best-effort. If metadata deletion fails, the referenced files remain intact.
- Add a private `_deletePhotoBestEffort` that ignores a missing file and logs other errors.
- The page tracks replaced or removed files and deletes them only after the entry update or draft save succeeds. Canceling an edit preserves the entry's original photo and deletes uncommitted replacements.
- Draft deletion on submit stays metadata-only, because the saved entry now owns the file.

Alternative considered: a periodic orphan sweep. Rejected: needs a full directory scan and cannot distinguish a draft photo from an orphan.

### 6. Cache decoded collections and bound completion history

- `LocalCollectionCodec` gains a `List<T>? _cache`. `load` returns a copy of the cache when present; a successful decode fills it; `save` replaces it; a decode failure clears it. Callers get a fresh list, so mutation cannot corrupt the cache.
- `CareScheduleDataSource.addCompletion` prunes after insert: keep the 20 most recent completions per `(plantId, taskType)` and drop the rest. Twenty keeps undo and recent context while making the collection size independent of plant age. Pruning runs on the already-decoded list, so it adds no I/O.
- `ScheduleEngine._findLastCompletion` replaces filter+sort with a single max scan.

Alternatives considered: retention by age (still grows with task count), and moving to a file or sqflite (correct long-term but a much larger change than these bugs justify). The codec cache already removes the repeated-decode cost; a file store stays a separate change.

### 7. Move image work to isolates with `Isolate.run`

- `ImagePreprocessor.preprocess` becomes a top-level function taking `Uint8List` and returning `Float32List`; the class method wraps it in `Isolate.run`. The function must be top-level or static so it can be sent to the isolate.
- `PlantPhotoTimelineDataSource.savePhotoFile` reads bytes on the UI isolate, runs decode+encode in one isolate call, and writes the encoded bytes back on the UI isolate.
- `CameraEstimationService` sends plane bytes to an isolate per processed frame and drops a frame when a computation is already in flight, so frames never queue.
- Errors thrown inside the isolate are rethrown to the caller unchanged; no error type mapping is added.

Alternative considered: `compute` from Flutter. Equivalent for this use; `Isolate.run` avoids the extra message-codec boilerplate for non-primitive results.

## Risks / Trade-offs

- [Isolate spawn cost per frame] → Live estimation already targets 1-2 FPS; dropping overlapping frames caps the cost. If profiling shows spawn overhead, move to a long-lived isolate with a port, which is contained to one file.
- [Pruning deletes completion history a future feature might want] → 20 per plant and task type is far more than scheduling needs; the bound is a single named constant and can be raised without a migration.
- [Per-field settings fallback can hide a systematically wrong field type] → The decode failure is still logged for top-level corruption, and each field falls back only for its own value.
- [Cached collections could go stale if another process writes SharedPreferences] → The app is the only writer on the device; the cache is cleared on decode failure and replaced on every save.
- [API 26/27 notification fix cannot be proven in unit tests] → Verify on an API 26 emulator once; the resource name change is otherwise covered by review and the existing notification tests.
- [Deleting a symptom photo is irreversible] → Deletion happens only with the owning record, matching the journal behavior the app already ships.

## Migration Plan

1. Land the codec cache and completion pruning first; existing stored collections decode unchanged, and the first write after upgrade prunes oversized histories.
2. Land settings per-field decoding and failure reporting; stored settings keep their values.
3. Land reminder gating, preset defaults, and the notification icon; the next reconciliation cancels reminders for built-in rules the user had disabled.
4. Land symptom photo cleanup and isolate work last; they touch no stored schema.

Rollback is a revert of the app version. Stored data remains readable because no record format changes; pruned completions are the only irreversible effect, and they are not user-visible.

## Open Questions

- None.
