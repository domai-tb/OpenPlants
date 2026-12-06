## MODIFIED Requirements

### Requirement: Missing model setup
The system SHALL require the persisted plant identification setting to be enabled and check model availability before starting camera inference. It SHALL provide setup actions when no model is installed.

#### Scenario: Identification opens without an installed model
- **WHEN** the user opens plant identification and no model is installed
- **THEN** the camera and inference flow are not started
- **AND** the page offers to open Model Information or the official Hugging Face download page
- **AND** the user can import a previously downloaded model archive

#### Scenario: Model is imported while identification is open
- **WHEN** the user returns from model import with a valid installed package
- **THEN** the identification page refreshes model status and makes the camera flow available only if identification is enabled

#### Scenario: Model is unavailable
- **WHEN** the user closes the download page or cancels archive selection without a model
- **THEN** identification remains unavailable with a clear setup action
- **AND** other app features remain usable

## ADDED Requirements

### Requirement: Plant identification is opt-in
The Settings page SHALL expose a persisted plant identification switch, off by default for new and existing installations with no saved value. Identification SHALL run only while enabled and a valid model is installed. Importing, migrating, replacing, or removing a model SHALL NOT change the switch.

#### Scenario: Disabled identification
- **WHEN** identification is disabled, including after an upgrade with a migrated model
- **THEN** the app does not start the identification camera or inference and offers a route to Settings
- **AND** other app features remain usable

#### Scenario: Enable without a model
- **WHEN** the user enables identification and no model is installed
- **THEN** the switch stays enabled and the app offers download and import actions without starting inference

#### Scenario: Disable and restart
- **WHEN** the user disables identification and later restarts the app
- **THEN** the switch remains off and the installed model is retained
- **AND** active inference finishes before its session is closed and no new inference starts

#### Scenario: Enable with a model
- **WHEN** the user enables identification with a valid installed model
- **THEN** the camera and inference flow are available and the setting persists across restart
