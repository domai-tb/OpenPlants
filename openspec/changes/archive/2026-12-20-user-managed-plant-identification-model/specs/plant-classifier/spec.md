# Spec Delta

## MODIFIED Requirements

### Requirement: ONNX session lifecycle
The system SHALL create one ONNX Runtime session from the active installed model on first use and reuse it for inference. It SHALL close the session before the package is replaced or removed.

#### Scenario: Session initialization on first inference
- **WHEN** the classifier receives its first request and a model is installed
- **THEN** it loads `model.onnx` and adjacent external data from the same package and reuses the created session

#### Scenario: Session reuse on subsequent inference
- **WHEN** the classifier receives another inference request while a session exists
- **THEN** it reuses that session without creating another one

#### Scenario: Session disposal
- **WHEN** the feature is disposed or the active package is about to change
- **THEN** the ONNX session and associated native resources are released

#### Scenario: Package changes during inference
- **WHEN** replacement or removal is requested while inference is running
- **THEN** new inference is blocked, active inference completes, and the session closes before package files change
- **AND** the next inference uses graph and labels from the same active package

#### Scenario: No model is installed
- **WHEN** inference is requested without an installed model
- **THEN** the classifier returns a model-not-installed error without loading Flutter model assets

### Requirement: Label file loading
The system SHALL load `labels.json` from the same installed model package as the ONNX graph and map integer output indices to Latin species names.

#### Scenario: Labels loaded from installed package
- **WHEN** the classifier initializes with an installed model
- **THEN** it decodes that package's `labels.json` for index-to-name lookup

#### Scenario: Labels loaded from asset
- **WHEN** a compatible legacy model cache is migrated
- **THEN** the bundled `labels.json` is copied into the installed package and decoded for lookup

#### Scenario: Missing labels file
- **WHEN** `labels.json` is missing or cannot be parsed
- **THEN** initialization fails with a descriptive error

### Requirement: Classifier package files stay paired
The classifier SHALL use the graph, external data, metadata, and labels from one active installation and SHALL NOT combine files from different installations.

#### Scenario: Package is replaced
- **WHEN** the active package is replaced
- **THEN** the old session closes and the next inference uses the new graph and matching labels

#### Scenario: Package files are incomplete
- **WHEN** a required installed file is missing or empty
- **THEN** the classifier returns a model-loading error and does not create a session from a partial package
