# model-info-display

## Purpose

Page showing ONNX model metadata, license, confidence behavior, and model-management actions.

## Requirements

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

### Requirement: Navigation to model info page

The system SHALL provide a navigation entry from the settings page and More > About to the Model Information page, and a route to it from the missing-model state in plant identification.

#### Scenario: Settings entry exists
- **WHEN** the user opens the settings page
- **THEN** a "Model Information" tile or list entry is visible

#### Scenario: About entry exists
- **WHEN** the user opens More > About
- **THEN** a "Model Information" tile or list entry is visible

#### Scenario: Navigation works
- **WHEN** the user taps "Model Information" in settings or About, or follows the missing-model action
- **THEN** the Model Information page is displayed

### Requirement: Model info page follows architecture pattern
The system SHALL implement the Model Information page using the project's 5-file Clean Architecture pattern: datasource, repository, usecases, entity, and page.

#### Scenario: Feature module exists
- **WHEN** the implementation is complete
- **THEN** `lib/pages/model_info/` contains `model_info_datasource.dart`, `model_info_repository.dart`, `model_info_usecases.dart`, `model_info_item_entity.dart`, and `model_info_page.dart`

#### Scenario: Dependency registration
- **WHEN** the app initializes
- **THEN** the model info use-case is registered in `lib/core/injection.dart` and exposed through `AppServices`

### Requirement: Metadata reflects installation state

The system SHALL derive available input/output details, label count, and confidence behavior from the active package metadata. Static source and license information SHALL remain available when no model is installed.

#### Scenario: Model metadata is available without a model
- **WHEN** Model Information loads with no model installed
- **THEN** the model source and license information remain visible
- **AND** the page identifies the model as not installed

#### Scenario: Installed model metadata is shown
- **WHEN** a valid model package is installed
- **THEN** the page displays its source revision when present, or its deterministic package fingerprint when absent
- **AND** input dimensions, label count, and confidence behavior come from package metadata
