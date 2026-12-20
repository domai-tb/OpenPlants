# Plant Inventory

## Purpose

Manage the user's plant collection: add, edit, delete, and view plants with photos, species, room assignment, and journal entry associations.

## Requirements

### Requirement: Photo capture triggers auto-identification on add-plant form
When the user captures or selects a photo on the add-plant form, the system SHALL automatically run the plant identification pipeline on that photo. While identification runs, the system SHALL display a loading indicator on the photo. After identification completes, the results SHALL be shown as selectable options below the photo.

#### Scenario: Photo triggers identification
- **WHEN** the user captures a photo via camera on the add-plant form
- **THEN** the system SHALL display the captured photo and begin identification automatically

#### Scenario: Gallery photo triggers identification
- **WHEN** the user selects a photo from the gallery on the add-plant form
- **THEN** the system SHALL display the selected photo and begin identification automatically

#### Scenario: Loading state during identification
- **WHEN** identification is in progress on the add-plant form
- **THEN** the system SHALL show a loading indicator on or beside the photo

#### Scenario: Error during identification
- **WHEN** identification fails (model error, inference error)
- **THEN** the system SHALL display an error message and the user can still set species manually or leave it blank

### Requirement: User can add a plant
The system SHALL allow users to create a new plant entry with name (required), optional photo, optional species, optional room (selected from defined rooms), optional notes, initial care status (default: happy), and an empty photo timeline. When the initial care status is `happy`, the system SHALL set `lastWateredAt` and `lastFertilizedAt` to the creation timestamp so the effective care status reflects the user's explicit choice.

#### Scenario: Add plant with minimal info
- **WHEN** user taps "Add plant" and enters only a name
- **THEN** the system creates a plant with name as entered, default care status "happy", `lastWateredAt` and `lastFertilizedAt` set to creation time, empty photo timeline, and all other fields empty

#### Scenario: Add plant with photo from gallery
- **WHEN** user taps "Add plant", fills in name, and picks a photo from the gallery
- **THEN** the system saves the photo to local storage, runs identification on the photo, displays results as selectable species options, and creates the plant with the photo linked as the first entry in its photo timeline

#### Scenario: Add plant with photo from camera
- **WHEN** user taps "Add plant", fills in name, and captures a photo with the camera
- **THEN** the system saves the photo to local storage, runs identification on the photo, displays results as selectable species options, and creates the plant with the photo linked as the first entry in its photo timeline

#### Scenario: Add plant with species selected from identification results
- **WHEN** identification results are shown and the user taps one of the result cards
- **THEN** the system sets that species on the plant and the species field shows the selected species name

#### Scenario: Add plant with manually entered species after identification
- **WHEN** identification results are shown and the user types a species name manually instead of tapping a result
- **THEN** the system uses the manually entered species instead of the identification result

#### Scenario: Add plant with room from picker
- **WHEN** user taps "Add plant", fills in name, and selects a room from the room picker dropdown
- **THEN** the system creates the plant with roomId referencing that room entity

#### Scenario: Add plant with all optional fields
- **WHEN** user taps "Add plant" and provides name, photo, species, room selection, and notes
- **THEN** the system creates a plant with all provided fields persisted and the photo added to its timeline

#### Scenario: Add plant with needs-water status
- **WHEN** user taps "Add plant", selects "Needs Water" care status, and saves
- **THEN** the system creates the plant with care status "needsWater" and `lastWateredAt` and `lastFertilizedAt` remain null

#### Scenario: Add plant with needs-fertilizer status
- **WHEN** user taps "Add plant", selects "Needs Fertilizer" care status, and saves
- **THEN** the system creates the plant with care status "needsFertilizer" and `lastWateredAt` and `lastFertilizedAt` remain null

### Requirement: Plant form shows room picker
The system SHALL display a dropdown picker in the plant form that lists all defined rooms, with an option to create a new room.

#### Scenario: Room picker shows existing rooms
- **WHEN** user opens the plant add/edit form and rooms exist
- **THEN** the system displays a dropdown with room names and a "+ New Room" trailing option

#### Scenario: Create room from plant form
- **WHEN** user taps "+ New Room" in the plant form's room picker
- **THEN** the system navigates to the room creation form, and upon creation returns to the plant form with the new room pre-selected

#### Scenario: No rooms defined shows empty state
- **WHEN** user opens the plant form and no rooms have been created
- **THEN** the system displays "No rooms defined" with a prompt to create one

### Requirement: User can edit a plant
The system SHALL allow users to modify any field of an existing plant entry and SHALL reconcile main-photo files against the previously persisted plant state.

#### Scenario: Edit plant name
- **WHEN** user opens a plant detail and changes the name
- **THEN** the system updates the plant's name and persists the change

#### Scenario: Replace plant photo
- **WHEN** user opens a plant detail and picks a new photo
- **THEN** the system saves the replacement and persists its reference before deleting the previously persisted photo file

#### Scenario: Remove plant photo
- **WHEN** user opens a plant detail and removes the existing photo
- **THEN** the system clears the photo reference and deletes the previously persisted photo file from disk

#### Scenario: Plant update persistence fails
- **WHEN** persistence fails while replacing or clearing a main photo
- **THEN** the system retains the old referenced photo file
- **AND** removes any unreferenced staged replacement
- **AND** reports a classified failure

### Requirement: User can delete a plant
The system SHALL allow users to permanently remove a plant from their collection. Confirmed deletion SHALL remove all records and files owned by that plant, including its main photo, growth photos, journal entries and attachments, symptoms, diagnoses, care completions, schedule actions and configuration, custom care rules, and drafts.

#### Scenario: Delete plant with confirmation
- **WHEN** user taps delete on a plant and confirms the dialog
- **THEN** the system removes every plant-owned record and file
- **AND** removes the plant record only after child cleanup completes
- **AND** deleted-plant records no longer appear in collection, timeline, history, symptom, diagnosis, or care queries

#### Scenario: Cancel delete
- **WHEN** user taps delete on a plant and cancels the confirmation dialog
- **THEN** the system does not modify the plant, its photos, or any metadata

#### Scenario: Retry interrupted deletion
- **WHEN** a deletion attempt stops after some child data is already absent
- **THEN** retrying the deletion treats missing child records and files as already removed
- **AND** completes removal of the remaining owned data

#### Scenario: Child cleanup fails
- **WHEN** an unexpected persistence or file error prevents child cleanup
- **THEN** the system reports the failure
- **AND** retains the plant record so deletion can be retried

### Requirement: Plant entity references journal entries
The system SHALL associate each plant with its journal entries via a plant identifier reference.

#### Scenario: Journal entries linked to plant
- **WHEN** user creates a journal entry for a specific plant
- **THEN** the entry is stored with the plant's identifier and appears only in that plant's journal

#### Scenario: Delete plant removes journal entries
- **WHEN** user deletes a plant that has journal entries
- **THEN** the system removes all associated journal entries and their photo files from disk

### Requirement: Plant has a dead/alive lifecycle state

Each plant SHALL have a lifecycle state independent of its care status: alive by default, or dead with the time it was marked dead. Plants persisted before this state existed SHALL load as alive.

#### Scenario: New plant starts alive
- **WHEN** a user creates a plant
- **THEN** the plant is alive and has no dead timestamp

#### Scenario: Pre-change plant loads as alive
- **WHEN** stored plant data has no lifecycle fields
- **THEN** the plant loads as alive with all existing fields unchanged

#### Scenario: Dead state persists across restart
- **WHEN** a plant is marked dead and the app restarts
- **THEN** the plant is still dead with the same dead timestamp

### Requirement: User can mark a plant as dead

The system SHALL show a red "Dead" action with a skull icon in place of the delete action on an alive plant's detail page. After confirmation, the system SHALL mark the plant dead and return to the "My Plants" dashboard. Marking dead SHALL retain the record and all plant-owned history.

#### Scenario: Confirm mark as dead redirects to dashboard
- **WHEN** user chooses "Dead" on an alive plant and confirms
- **THEN** the plant becomes dead with the confirmation time as its dead timestamp
- **AND** the user is returned to the "My Plants" dashboard
- **AND** no plant-owned record or file is removed

#### Scenario: Cancel mark as dead
- **WHEN** user chooses "Dead" and cancels the confirmation
- **THEN** the plant remains alive and unchanged

### Requirement: User can mark a dead plant as alive

The system SHALL show an "Alive?!" action with a sprout icon in place of the delete action on a dead plant's detail page. Choosing it SHALL clear the dead timestamp and preserve the stored care status and history, so care scheduling resumes.

#### Scenario: Mark dead plant as alive
- **WHEN** user chooses "Alive?!" on a dead plant
- **THEN** the plant is alive, its dead timestamp is cleared, and its prior care status and history are intact

### Requirement: Permanent deletion lives on the edit page

The system SHALL offer permanent plant deletion only from the edit page, behind a confirmation dialog, in place of any delete action on the detail page. A dead plant SHALL NOT be deletable until it is marked alive again, because dead plants cannot be edited.

#### Scenario: Delete plant from edit page
- **WHEN** user opens an alive plant's edit page, chooses delete, and confirms
- **THEN** the system removes the plant and all plant-owned records and files as for any deletion
- **AND** the user is returned to the "My Plants" dashboard

#### Scenario: Dead plant has no delete action
- **WHEN** user views a dead plant's detail page
- **THEN** no delete action is available anywhere for that plant

### Requirement: A dead plant is read-only

A dead plant's detail page SHALL show its retained history and dead state, but SHALL NOT offer editing, care actions, symptom logging/resolving, diagnosis, journal entry points, care-rule editing, photo additions, or light assessment. The metrics entry point SHALL remain available. The stored care status SHALL NOT be displayed for a dead plant.

#### Scenario: Dead plant options unavailable
- **WHEN** user views a dead plant's detail page
- **THEN** edit, log-symptom, diagnose, journal, and add-photo actions are not visible
- **AND** water/fertilize buttons are not visible
- **AND** no care-status value is shown
- **AND** the metrics action remains available

#### Scenario: Dead plant history remains visible
- **WHEN** user views a dead plant's detail page
- **THEN** its photos, journal entries, symptoms, metrics, and care history remain readable

### Requirement: Care actions do not mutate a dead plant

Marking a dead plant as watered or fertilized, completing a care task for it, or logging a symptom for it SHALL NOT change its lifecycle state, care timestamps, or care status.

#### Scenario: Water or fertilize a dead plant
- **WHEN** a watered/fertilized action is attempted for a dead plant
- **THEN** the plant remains dead and its last-watered/last-fertilized timestamps are unchanged

#### Scenario: Complete a care task for a dead plant
- **WHEN** a stale care task for a dead plant is completed
- **THEN** no completion or journal entry is recorded for that plant

#### Scenario: Symptom logged against a dead plant
- **WHEN** a severe symptom would normally auto-update care status
- **THEN** a dead plant's lifecycle state and care status remain unchanged
