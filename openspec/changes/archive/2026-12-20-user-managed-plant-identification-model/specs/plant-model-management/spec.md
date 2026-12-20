# Spec Delta

## MODIFIED Requirements

### Requirement: Model files are distributed separately from the app
The official OpenPlants ONNX repository SHALL provide `model.onnx`, `model.onnx.data`, `labels.json`, and `onnx_export_info.json` as separate root files. The Android app SHALL NOT bundle the ONNX graph or external model data, and its build SHALL NOT require model export.

#### Scenario: Model files are obtained from the official repository
- **WHEN** a user starts the in-app model download
- **THEN** the app downloads the four runtime files from the official Hugging Face ONNX repository over HTTPS
- **AND** all four files come from one repository revision
- **AND** the app does not require browser download or local-file selection
- **AND** inference remains on-device

#### Scenario: App package is built without model weights
- **WHEN** the Android app is built from a clean checkout without model export
- **THEN** the build succeeds without model files in Flutter assets
- **AND** the APK contains neither `model.onnx` nor `model.onnx.data`

### Requirement: Model installation is durable and manageable
The system SHALL store the active model file set in app-private persistent storage and expose its installed state, optional source revision, package fingerprint, replacement, and removal through Model Information. Removing a model SHALL delete only its dedicated files.

#### Scenario: Model is installed
- **WHEN** all required files are valid and an ONNX session can be created from the staged graph
- **THEN** the app activates the complete file set as one installation
- **AND** classifier sessions use its graph, external data, metadata, and matching labels

#### Scenario: Model is replaced or removed
- **WHEN** the user replaces or removes an installed model
- **THEN** new inference is blocked, in-flight inference completes, and the session closes before files change
- **AND** cached labels are invalidated with the session
- **AND** plant records and app settings remain unchanged

#### Scenario: Metadata has no source revision
- **WHEN** a valid installed model has no non-empty `source_revision`
- **THEN** Model Information identifies it by its deterministic package fingerprint

#### Scenario: App is upgraded with a compatible legacy cache
- **WHEN** the app finds a complete legacy cache whose identity and graph, sidecar, and bundled label digests match a shipped verified allowlist entry
- **THEN** it validates and migrates the files without enabling plant identification

#### Scenario: Legacy cache cannot be verified
- **WHEN** the cache identity or any required digest has no exact allowlist entry
- **THEN** migration is skipped and the user is offered the in-app model download

#### Scenario: No compatible model exists
- **WHEN** no installed model or verifiable legacy cache exists
- **THEN** the app reports the model as absent and offers an in-app download without blocking other app features

### Requirement: Package fingerprint identifies file contents
The system SHALL compute a deterministic SHA-256 fingerprint from the required files in canonical order when downloading them. The fingerprint SHALL identify content only and SHALL NOT be described as proof of publisher authenticity.

#### Scenario: Identical file sets have the same fingerprint
- **WHEN** the same four file contents are downloaded more than once
- **THEN** they produce the same package fingerprint

#### Scenario: Any file content changes
- **WHEN** any required file content changes
- **THEN** the resulting package fingerprint changes

## ADDED Requirements

### Requirement: Model files are downloaded as one package
The system SHALL download the four runtime files from the official public Hugging Face repository only after a user requests the download. It SHALL not import model files from local storage or download model updates automatically.

#### Scenario: User starts a model download
- **WHEN** the user chooses Download model
- **THEN** the app downloads `model.onnx`, `model.onnx.data`, `labels.json`, and `onnx_export_info.json` from one repository revision
- **AND** the app shows download progress

#### Scenario: User cancels a download
- **WHEN** the user cancels an in-progress download
- **THEN** temporary files are discarded
- **AND** the active model and settings remain unchanged

#### Scenario: Download cannot reach the repository
- **WHEN** a request fails, times out, or the device has no network access
- **THEN** the app reports a retryable download error
- **AND** the active model and settings remain unchanged

### Requirement: Downloaded model files are validated before activation
The system SHALL stream downloaded files into staging and reject incomplete, oversized, unreadable, corrupt, or incompatible packages before changing the active model.

#### Scenario: Downloaded files exceed supported size or cannot be read
- **WHEN** a downloaded file is empty, unreadable, or the combined file size exceeds 1 GiB
- **THEN** the download fails, temporary state is cleaned up, and the current installation is preserved

#### Scenario: Metadata or ONNX contract is incompatible
- **WHEN** metadata names or shapes conflict with `pixel_values` `[1, 3, 224, 224]` and `logits` `[1, 14829]`, a declared dtype conflicts, or the actual ONNX session does not expose those names, shapes, and float32 types
- **THEN** the package is rejected before activation and the current installation remains unchanged

#### Scenario: Current repository metadata omits optional fields
- **WHEN** `source_model` is `.`, `source_revision` is null, or `output_dtype` is absent, as in the current official repository
- **THEN** the package is accepted if supported input/output metadata, actual ONNX contract, output semantics, and labels validate
- **AND** the app uses the package fingerprint instead of claiming a source revision

#### Scenario: Current output semantics are present
- **WHEN** metadata uses `raw logits; apply softmax if probabilities are needed`
- **THEN** the package is accepted and Model Information describes the app's softmax behavior

#### Scenario: Labels do not match model output
- **WHEN** labels are not non-empty strings indexed exactly from `0` through `14828`
- **THEN** the package is rejected before activation and the current installation remains unchanged

#### Scenario: Staged ONNX session cannot be created
- **WHEN** the graph is corrupt or ONNX session creation fails
- **THEN** the download fails and the current installation remains unchanged

#### Scenario: Activation is interrupted
- **WHEN** the app stops during replacement and restarts
- **THEN** recovery selects a complete old or new installation before model access
- **AND** an uncommitted replacement does not displace the old installation

## REMOVED Requirements

### Requirement: Individual model files are imported as one package
**Reason**: Users now download the official files directly in the app instead of selecting local files.
**Migration**: Use Download model from Model Information, onboarding, Settings, or the missing-model screen.

### Requirement: Selected model files are validated before activation
**Reason**: The app no longer accepts files selected from local storage.
**Migration**: Apply the same compatibility and integrity checks to downloaded files before activation.
