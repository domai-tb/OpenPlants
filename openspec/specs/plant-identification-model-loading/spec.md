## Purpose

User-managed model loading: plant identification uses model packages downloaded on request, not the Flutter asset bundle. Package contract lives in `plant-model-management`.

## Requirements

### Requirement: Model loading uses installed packages
The system SHALL load the identification model from the active user-installed file set defined by `plant-model-management`, not from bundled model assets. Loading and inference SHALL require the persisted plant identification setting to be enabled and a valid model package to be installed.

#### Scenario: Loading resolves to installed package
- **WHEN** identification is enabled and initializes the model
- **THEN** it uses the active installed package or reports that no model is installed

#### Scenario: Identification is disabled
- **WHEN** a caller requests model loading while identification is disabled
- **THEN** the system reports that identification is disabled without creating a session

#### Scenario: No model is installed
- **WHEN** identification is requested while no valid model package is installed
- **THEN** the system reports that the model is not installed before creating a session or starting inference

#### Scenario: Model file set is incomplete
- **WHEN** the active package is missing a required model file
- **THEN** loading fails without reading model files from Flutter assets
