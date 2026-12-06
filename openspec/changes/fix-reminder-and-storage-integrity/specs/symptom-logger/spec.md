## ADDED Requirements

### Requirement: Symptom photo files follow the entry lifecycle

The system SHALL store symptom photos as app-private files and SHALL delete the file when its symptom entry is deleted, when the owning plant is deleted (including a photo held only by that plant's draft), when the photo is replaced, and when the user removes the photo from the form. Deleting an entry whose photo file is already missing SHALL succeed without error.

#### Scenario: Deleting an entry deletes its photo

- **WHEN** the user deletes a symptom entry that has a photo
- **THEN** the system removes the entry record and deletes the photo file

#### Scenario: Deleting a plant deletes its symptom photos

- **WHEN** the user deletes a plant that has symptom entries with photos
- **THEN** the system deletes every symptom photo file belonging to that plant

#### Scenario: Replacing a photo deletes the previous file

- **WHEN** the user captures or selects a different photo for an existing entry
- **THEN** the system saves the new file and deletes the previous one

#### Scenario: Removing a photo deletes the file

- **WHEN** the user removes the photo from the symptom form
- **THEN** the system deletes the file and clears the stored photo path

#### Scenario: Discarding a plant's draft deletes its unsaved photo

- **WHEN** the user deletes a plant whose symptom draft contains a photo that no saved entry references
- **THEN** the system deletes that draft photo file

#### Scenario: Missing photo file does not fail deletion

- **WHEN** an entry is deleted but its photo file no longer exists on disk
- **THEN** the deletion completes successfully and the entry is removed
