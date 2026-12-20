# Spec Delta

## ADDED Requirements

### Requirement: Privacy promises disclose model download
The privacy page SHALL explain that a user-requested model download uses internet access while photos, plant data, and identification remain on-device.

#### Scenario: "Works Locally" promise is displayed
- **WHEN** the privacy page is rendered
- **THEN** a row or card SHALL explain that plant photos and identification are processed on-device
- **AND** it SHALL state that internet access is needed to download the optional model

#### Scenario: "No Account Required" promise is displayed
- **WHEN** the privacy page is rendered
- **THEN** a row or card SHALL explain that no sign-up, login, or account creation is needed

#### Scenario: "Photos Stay Private" promise is displayed
- **WHEN** the privacy page is rendered
- **THEN** a row or card SHALL explain that plant photos are processed on-device and are never uploaded

#### Scenario: "No Tracking" promise is displayed
- **WHEN** the privacy page is rendered
- **THEN** a row or card SHALL explain that the app uses no analytics or ad trackers
- **AND** it SHALL disclose that a user-requested model download contacts the official Hugging Face repository
- **AND** it SHALL state that photos and plant data are not sent with that download

### Requirement: Optional model download during onboarding
The onboarding flow SHALL offer a skippable in-app model download. Model setup SHALL NOT be required to finish onboarding.

#### Scenario: User downloads a model during onboarding
- **WHEN** the user downloads a valid model package
- **THEN** the app installs the model without enabling plant identification
- **AND** onboarding can continue to completion

#### Scenario: User skips model setup
- **WHEN** the user skips the setup step without an installed model
- **THEN** onboarding completes normally
- **AND** the user can download the model later from Model Information, Settings, or plant identification

#### Scenario: Download is cancelled or fails
- **WHEN** the user cancels the download or a download or validation error occurs
- **THEN** onboarding remains usable and can still be completed without the model
- **AND** any previously installed model remains available

## REMOVED Requirements

### Requirement: Four privacy promises are stated
**Reason**: The old copy claimed no internet or external service was needed, which is not accurate for an in-app Hugging Face download.
**Migration**: Disclose the user-requested model download while retaining the local-processing and photo-privacy promises.

### Requirement: Optional plant identification model setup
**Reason**: The old setup offered browser download and local-file import.
**Migration**: Use the optional in-app Download model action.
