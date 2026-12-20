# Spec Delta

## ADDED Requirements

### Requirement: Dead plants generate no care tasks

The schedule SHALL NOT produce care tasks for a dead plant: no built-in tasks, no custom-rule tasks, and no metric-alert tasks. Past completions for the plant SHALL remain in its history.

#### Scenario: Dead plant excluded from schedule
- **WHEN** the schedule is computed and the collection contains a dead plant with enabled rules
- **THEN** no tasks are returned for that plant
- **AND** tasks for alive plants are unaffected

#### Scenario: Revived plant returns to schedule
- **WHEN** a dead plant is marked alive again
- **THEN** the schedule resumes producing its tasks from its existing completion history

#### Scenario: Dead plant history retained
- **WHEN** a plant is marked dead
- **THEN** its past task completions remain queryable in its task history
