## 1. Collection cache and bounded history

- [x] 1.1 Add an in-memory cache to `LocalCollectionCodec`: fill it after a successful decode, return a fresh copy from `load`, replace it in `save`, and clear it on any decode failure.
- [x] 1.2 Prune `CareScheduleDataSource.addCompletion` after insert, keeping the 20 most recent completions per `(plantId, taskType)`; expose the bound as a named constant.
- [x] 1.3 Replace the filter-and-sort in `ScheduleEngine._findLastCompletion` with a single most-recent scan.
- [x] 1.4 Extend `test/local_collection_codec_test.dart` to prove repeated loads decode once and that callers cannot mutate the cache.
- [x] 1.5 Add a care-schedule storage test proving pruning keeps the newest completion, drops only superseded entries, and leaves the computed schedule unchanged.
- [x] 1.6 Add a test proving journal, symptom, diagnosis, and measurement collections are not touched by completion pruning.

## 2. Settings resilience

- [x] 2.1 Rewrite `Settings.fromJson` to type-check each field and fall back per field instead of throwing on a wrong type.
- [x] 2.2 Add a `loadFailure` field to `SettingsController` populated with a `CollectionDecodeFailure` for `app_settings_json_v1` when the stored value is unparseable; log it and keep the raw value untouched.
- [x] 2.3 Add tests for malformed JSON, a missing field, and a wrong-typed field, asserting the raw stored string is unchanged after load.
- [x] 2.4 Add a test proving a settings update after a decode failure writes a complete valid value that loads cleanly on the next start.

## 3. Reminder correctness

- [x] 3.1 In `NotificationReconciler.reconcileCurrentState`, skip a built-in task when its rule exists and `reminderEnabled` is false; keep the default reminder for built-in tasks with no rule.
- [x] 3.2 Change `NotificationUsecases.initialize` to pass the bare `ic_launcher_monochrome` resource name.
- [x] 3.3 Ensure `speciesCarePresets` creates reminders disabled and update the assertion in `test/species_care_presets_test.dart:165`.
- [x] 3.4 Add reconciler tests for: built-in rule with `reminderEnabled` false produces no notification and cancels a previous one; built-in task with no rule still schedules; re-enabling the reminder schedules again.
- [x] 3.5 Add a test proving a newly created plant with a known species produces no pending notification.
- [ ] 3.6 Verify the icon fix on an API 26 or 27 emulator: install, grant notification permission, and confirm a scheduled reminder is delivered.

## 4. Symptom photo lifecycle

- [x] 4.1 Add `_deletePhotoBestEffort` to `SymptomLoggerRepository` and delete the photo in `deleteEntry`.
- [x] 4.2 Delete every entry photo and the draft photo in `deleteEntriesForPlant` after metadata deletion succeeds.
- [x] 4.3 In `SymptomLoggerPage`, delete the previous photo file when a new capture replaces it and when the user removes the photo.
- [x] 4.4 Add repository tests for entry deletion, plant deletion, draft photo deletion, and a missing file not failing deletion.
- [x] 4.5 Add a widget test proving Remove Photo deletes the file and clears the stored path.

## 5. Background image processing

- [x] 5.1 Extract image preprocessing into a top-level function and call it through `Isolate.run` from `ImagePreprocessor.preprocess`.
- [x] 5.2 Move decode and JPEG encoding in `PlantPhotoTimelineDataSource.savePhotoFile` into one isolate call, keeping file reads and writes on the UI isolate.
- [x] 5.3 Move brightness computation in `CameraEstimationService` to an isolate and drop a camera frame when a computation is already running.
- [x] 5.4 Add tests proving preprocessed tensors, encoded bytes, and brightness values match the on-isolate results, and that isolate errors reach the caller unchanged.
- [ ] 5.5 Confirm on a mid-range device or emulator that identification, photo save, and live light estimation keep animating without visible stalls.

## 6. Verification

- [x] 6.1 Run `fvm dart format --line-length=120 lib test`.
- [x] 6.2 Run `fvm flutter analyze` and resolve every issue.
- [x] 6.3 Run `fvm flutter test --dart-define=platform=vm` and confirm the full suite passes.
- [x] 6.4 Run `openspec validate fix-reminder-and-storage-integrity --strict`.
