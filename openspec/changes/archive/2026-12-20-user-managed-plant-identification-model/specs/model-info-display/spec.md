# Spec Delta

## ADDED Requirements

### Requirement: Model information supports downloading and managing the model
The Model Information page SHALL show model details and provide in-app download, replacement, and removal actions.

#### Scenario: Page shows model identity
- **WHEN** the user opens Model Information
- **THEN** the model name and installed source revision are shown when metadata provides one
- **AND** the installed package fingerprint is shown when source revision is unavailable
- **AND** the page clearly identifies when no model is installed

#### Scenario: Page shows license and technical details
- **WHEN** the user views Model Information
- **THEN** the model license identifier is displayed
- **AND** installed model input dimensions and label count come from package metadata

#### Scenario: Page shows confidence behavior
- **WHEN** the user views Model Information
- **THEN** a human-readable description of raw logits and app-side softmax is shown

#### Scenario: User starts a model download
- **WHEN** the user chooses Download model
- **THEN** the app downloads the official runtime files in-app and shows progress
- **AND** it does not open a file picker

#### Scenario: Download succeeds
- **WHEN** all downloaded files pass validation and activation succeeds
- **THEN** Model Information refreshes and shows the installed package

#### Scenario: Download is cancelled or fails
- **WHEN** the user cancels the download or a download or validation error occurs
- **THEN** Model Information shows a retryable error
- **AND** any previously installed model remains available

#### Scenario: User removes installed model
- **WHEN** the user confirms removal of the installed model
- **THEN** only the model's app-private files are deleted
- **AND** app settings and plant records remain unchanged

## REMOVED Requirements

### Requirement: Model info page displays metadata
**Reason**: The former requirement used a browser link and local-file picker as model acquisition actions.
**Migration**: Use the in-app Download model action; retain installed metadata display and model removal.
