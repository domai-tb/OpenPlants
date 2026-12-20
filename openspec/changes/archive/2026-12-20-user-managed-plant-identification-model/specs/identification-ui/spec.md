# Spec Delta

## MODIFIED Requirements

### Requirement: Plant identification is opt-in
The system SHALL persist a plant identification setting that defaults to off when unset. Identification SHALL run only while enabled and a valid model is installed.

#### Scenario: Identification is disabled
- **WHEN** the setting is off, including after upgrade with a migrated model
- **THEN** the app does not start the identification camera or inference
- **AND** the user can reach Settings to enable identification

#### Scenario: Enable without a model
- **WHEN** the user attempts to enable identification while no valid model is installed
- **THEN** the setting remains off
- **AND** Settings offers Download model
- **AND** downloading a model does not enable identification automatically

#### Scenario: Disable and restart
- **WHEN** the user disables identification and restarts the app
- **THEN** the setting remains off and the installed model is retained
- **AND** active inference finishes before its session closes and no new inference starts

#### Scenario: Enable with an installed model
- **WHEN** the user enables identification with a valid model installed
- **THEN** camera and inference become available and the setting persists across restart

#### Scenario: Model management does not change the setting
- **WHEN** a model is downloaded, migrated, replaced, or removed
- **THEN** the plant identification setting remains unchanged
- **AND** identification remains unavailable whenever no valid model is installed

#### Scenario: Model is removed while identification is enabled
- **WHEN** the installed model is removed while the setting is on
- **THEN** the setting value remains unchanged but identification is unavailable
- **AND** Settings shows that the model is missing and offers Download model
- **AND** the user can still turn the setting off

## ADDED Requirements

### Requirement: Missing-model identification recovery
The system SHALL check model availability before identification starts and offer download or manual-entry paths when no valid model is installed.

#### Scenario: Identification opens without an installed model
- **WHEN** the user opens plant identification and no model is installed
- **THEN** the camera and inference flow are not started
- **AND** the page offers Model Information and Download model actions

#### Scenario: Model is downloaded while identification is open
- **WHEN** a valid model download completes while plant identification is open
- **THEN** the page refreshes model status
- **AND** camera inference is available only if identification is enabled

#### Scenario: Model is unavailable
- **WHEN** the user cancels or a model download fails
- **THEN** identification remains unavailable with a clear download action
- **AND** other app features remain usable

#### Scenario: Add-plant identification starts without an installed model
- **WHEN** the user starts identification from the add-plant form and no valid model is installed
- **THEN** the app checks availability before starting camera or inference
- **AND** it offers Download model and manual plant entry
- **AND** the add-plant form state is preserved

## REMOVED Requirements

### Requirement: Missing model setup
**Reason**: The old setup offered browser download and local-file import.
**Migration**: Use the in-app Download model action and the missing-model recovery flow.
