## MODIFIED Requirements

### Requirement: Model loading uses installed packages
The system SHALL load the identification model from the installed user-managed package as defined by `plant-model-management`, not from bundled assets. Loading and inference SHALL require the persisted plant identification setting to be enabled.

#### Scenario: Loading resolves to installed package
- **WHEN** plant identification is enabled and initializes the model
- **THEN** it uses the active installed package or reports the model as absent

#### Scenario: Identification is disabled
- **WHEN** a caller requests model loading while plant identification is disabled
- **THEN** the system reports that identification is disabled without creating a session
