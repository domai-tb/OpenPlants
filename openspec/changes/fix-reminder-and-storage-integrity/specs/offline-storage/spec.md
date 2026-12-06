## ADDED Requirements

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
