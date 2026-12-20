# Offline Storage Specification

## Purpose

Keep plant data available offline while preserving stored user data when persistence fails.

## Requirements

### Requirement: Plant data persists locally via SharedPreferences
The system SHALL store all plant metadata (name, species, room, notes, care status, timestamps, photo path, UUID) as a JSON-serialized list under a dedicated `shared_preferences` key (`plant_collection_v1`), separate from the app settings key.

#### Scenario: Save on add or edit
- **WHEN** user adds or edits a plant
- **THEN** the system serializes the full plant list to JSON and writes it to `shared_preferences` within 500 ms

#### Scenario: Load on startup
- **WHEN** the app starts and the collection page initializes
- **THEN** the system reads the JSON blob from `shared_preferences`, deserializes it, and provides it as the current plant list

#### Scenario: Empty prefs key returns empty list
- **WHEN** no `plant_collection_v1` key exists in shared_preferences
- **THEN** the system returns an empty plant list without error

### Requirement: Plant photos persist on local filesystem
The system SHALL store plant photos as individual files in the app's documents directory under a `plant_photos/` subdirectory. The entity stores only the absolute file path.

#### Scenario: Photo saved on add
- **WHEN** user picks a photo for a new plant
- **THEN** the system copies the image file to `{documentsDir}/plant_photos/{uuid}.jpg` and stores the path on the entity

#### Scenario: Photo replaced on edit
- **WHEN** user replaces a plant's photo
- **THEN** the system deletes the old photo file, copies the new one, and updates the path on the entity

#### Scenario: Photo deleted on plant removal
- **WHEN** user deletes a plant that has a photo
- **THEN** the system deletes the photo file from the filesystem before removing the entity from the list

### Requirement: Persisted collection corruption is preserved and reported
Every SharedPreferences-backed collection SHALL distinguish an absent key from unreadable or invalid stored content. The system MUST preserve the raw stored value and report a classified persistence failure when JSON, top-level collection shape, schema migration, or record decoding fails.

#### Scenario: Missing collection is empty
- **WHEN** a collection key does not exist
- **THEN** the data source returns an empty collection without error

#### Scenario: Malformed JSON is reported
- **WHEN** a collection key contains malformed JSON
- **THEN** the data source reports a classified decode failure identifying the collection
- **AND** leaves the raw stored value unchanged

#### Scenario: Wrong top-level shape is reported
- **WHEN** a collection key contains valid JSON that is not the expected list shape
- **THEN** the data source reports a classified shape failure
- **AND** leaves the raw stored value unchanged

#### Scenario: Invalid record is reported without partial save
- **WHEN** one record in a stored collection cannot be decoded or migrated
- **THEN** the data source reports the failing record index
- **AND** does not return a partial collection as writable state
- **AND** leaves every raw record unchanged

#### Scenario: Mutation after failed load is blocked
- **WHEN** an add, update, or delete operation cannot first load its collection without a persistence failure
- **THEN** the operation fails without writing a replacement collection

#### Scenario: Known older schema is migrated
- **WHEN** a stored record matches a supported older schema
- **THEN** the data source migrates and decodes the record without discarding unrelated records

### Requirement: App settings corruption is preserved and reported

The system SHALL treat stored app settings as their own persistence unit, separate from collection keys. When the stored settings value cannot be decoded, the system MUST preserve the raw stored value, report a classified persistence failure, and start with explicit defaults for that session. The system MUST NOT silently replace the stored value with defaults. A later explicit settings change by the user MAY write a complete new settings value.

#### Scenario: Malformed settings are preserved and reported

- **WHEN** the stored settings value is not valid JSON or does not decode to a settings object
- **THEN** the system reports a classified settings failure
- **AND** leaves the raw stored value unchanged
- **AND** starts the app with default settings

#### Scenario: Corrupt settings do not block startup

- **WHEN** the app starts with an undecodable settings value
- **THEN** the app reaches its first screen with default theme, locale, units, onboarding state, and notification settings

#### Scenario: Missing settings field does not reset other fields

- **WHEN** the stored settings object omits one known field but contains valid values for the others
- **THEN** the omitted field uses its default and every present field keeps its stored value

#### Scenario: Explicit settings change replaces the corrupt value

- **WHEN** the user changes any setting after a settings decode failure
- **THEN** the system writes a complete, valid settings value and later starts decode it successfully

### Requirement: Derived schedule history is bounded

The system SHALL retain only the care-task completion history needed to compute current and upcoming due dates, and SHALL NOT allow derived history to grow without limit. The system MUST NOT automatically delete user-authored records: journal entries, symptom logs, diagnosis results, or metric measurements.

#### Scenario: Old completions are pruned on write

- **WHEN** a plant's completion history for a task type exceeds the retained bound and a new completion is saved
- **THEN** the system drops the oldest completions beyond the bound and keeps the most recent ones

#### Scenario: Most recent completion is always retained

- **WHEN** pruning runs for a plant and task type
- **THEN** the latest completion for that task type remains stored

#### Scenario: Schedule output is unchanged by pruning

- **WHEN** the schedule is computed before and after pruning a completion history that only contains superseded entries
- **THEN** both computations produce the same due dates and statuses

#### Scenario: User-authored records are never pruned

- **WHEN** any pruning or maintenance operation runs
- **THEN** journal entries, symptom logs, diagnosis results, and metric measurements are left untouched until the user deletes them
