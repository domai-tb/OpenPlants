## Why

A full-repo audit found user-facing defects that the existing specs either already forbid or never cover: built-in care reminders ignore the per-rule reminder switch, notification setup breaks on Android 8.0/8.1, new plants arrive with up to eight reminders enabled, corrupt settings silently reset the whole app, symptom photos are never deleted, heavy image work blocks the UI, and schedule history grows without bound. These are correctness and data-safety bugs in an app whose only storage is the device itself, so there is no server-side copy to recover from.

## What Changes

- Built-in care tasks SHALL honor the reminder switch on their care rule. A built-in task with a rule whose `reminderEnabled` is false produces no pending notification, and any previously scheduled one is canceled.
- Notification initialization SHALL use the bare Android drawable resource name so reminders work on every supported Android version, including API 26 and 27.
- Species care presets SHALL be created with reminders disabled, matching the existing `species-care-presets` requirement. A new plant therefore starts with no pending reminders until the user enables one.
- Loading corrupt app settings SHALL preserve the stored raw value and report a classified failure instead of silently replacing all settings with defaults. The user keeps onboarding state, locale, units, and notification preferences or is told they could not be read.
- Symptom photo files SHALL be deleted when their entry is deleted, when the plant is deleted, and when the photo is replaced or removed in the form. No orphan files remain in `symptom_photos/`.
- Image decode, EXIF baking, resize, JPEG encoding, and frame brightness computation SHALL run off the UI isolate for plant identification, photo timeline saves, and light estimation.
- Derived care history SHALL be bounded to what scheduling needs, and collection reads SHALL be cached in memory instead of re-decoding the whole collection on every access. User-authored records (journal, symptom, diagnosis, measurements) SHALL NOT be auto-deleted.

## Capabilities

### New Capabilities

- `background-image-processing`: heavy image operations for identification, photo timeline, and light estimation run off the UI isolate so the interface keeps responding.

### Modified Capabilities

- `local-care-notifications`: built-in task reminders respect the per-rule reminder switch, and notification setup works on all supported Android versions.
- `species-care-presets`: preset rules never enable reminders, so plant creation schedules no notifications.
- `offline-storage`: corrupt app settings are preserved and reported rather than reset, and derived schedule history is bounded.
- `symptom-logger`: symptom photo files follow the entry lifecycle and are removed on delete, replace, and clear.

## Impact

- `lib/pages/notifications/notification_reconciler.dart`, `notification_usecases.dart`
- `lib/pages/care_schedule/species_care_presets.dart`, `care_rules_section.dart`
- `lib/core/settings.dart`
- `lib/pages/symptom_logger/symptom_logger_page.dart`, `symptom_logger_repository.dart`, `symptom_logger_usecases.dart`
- `lib/pages/plant_collection/plant_data_cleanup.dart`
- `lib/pages/plant_identification/classifier/image_preprocessor.dart`, `plant_classifier_datasource.dart`
- `lib/pages/plant_photo_timeline/plant_photo_timeline_datasource.dart`
- `lib/pages/light_assessment/camera_estimation_service.dart`
- `lib/core/local_collection_codec.dart`, `lib/pages/care_schedule/care_schedule_datasource.dart`, `schedule_engine.dart`
- Tests for the reconciler, presets, settings load, symptom cleanup, and collection retention
- No new dependencies, no schema-breaking change to stored records, no change to user-authored data retention
