## Purpose

Defines the privacy information displayed during OpenPlant's first-run onboarding flow, ensuring every new user understands the app's local-first, privacy-friendly architecture before entering the app.

## Requirements

### Requirement: Privacy page is displayed during onboarding

The system SHALL display a dedicated privacy page as the second step in the first-run onboarding flow, appearing after the welcome/intro page and before the preferences page. The page SHALL explain the app's privacy model using four distinct statements presented as icon-labelled cards or rows.

#### Scenario: New user sees privacy page during onboarding
- **WHEN** a user launches OpenPlant for the first time
- **AND** the onboarding flow begins
- **AND** the user taps "Next" on the intro page
- **THEN** the system SHALL display the privacy page as the next screen
- **AND** the privacy page SHALL contain a title and four privacy statements

#### Scenario: Each privacy statement has an icon, heading, and body
- **WHEN** the privacy page is displayed
- **THEN** each privacy statement SHALL include a Material icon
- **AND** a bold heading (one or two words)
- **AND** a short body sentence explaining the promise

#### Scenario: "Next" advances to preferences
- **WHEN** the user is on the privacy page
- **AND** the user taps the "Next" button
- **THEN** the system SHALL advance to the preferences page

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

### Requirement: Privacy summary is visible on the intro page

The intro (welcome) page SHALL include a compact visual privacy summary below the hint text, showing the four privacy promises as a bulleted or badge-style list with small icons and short labels.

#### Scenario: Intro page shows privacy summary badges
- **WHEN** the intro page is displayed during onboarding
- **THEN** the page SHALL display a compact list of four privacy badges below the hint text
- **AND** each badge SHALL consist of a small icon and a short label (e.g. "Local", "No account", "Private photos", "No trackers")

### Requirement: All privacy copy is localised

The privacy page content and the intro-page summary SHALL use localised strings from the app's ARB files for both English and German locales.

#### Scenario: Privacy page uses localised English strings
- **WHEN** the device locale is English
- **THEN** the privacy page SHALL display English text from `l10n_en.arb`

#### Scenario: Privacy page uses localised German strings
- **WHEN** the device locale is German
- **THEN** the privacy page SHALL display German text from `l10n_de.arb`

### Requirement: Onboarding completion is unchanged

Completing the onboarding (after the preferences page) SHALL still set `didCompleteOnboarding = true` via the existing `_applySettings()` method. The new privacy page SHALL NOT change the settings model or completion logic.

#### Scenario: Onboarding still completes after privacy page
- **WHEN** the user navigates through intro → privacy → preferences
- **AND** taps "Finish" on the preferences page
- **THEN** `didCompleteOnboarding` SHALL be set to `true`
- **AND** the user SHALL be taken to the HomePage on subsequent launches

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
