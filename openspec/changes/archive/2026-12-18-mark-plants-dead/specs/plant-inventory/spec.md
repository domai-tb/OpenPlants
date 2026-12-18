# Spec Delta

## ADDED Requirements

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
