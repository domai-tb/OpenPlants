# Spec Delta

## ADDED Requirements

### Requirement: Dead plants have no pending notifications

The system SHALL NOT schedule notifications for a dead plant, and SHALL cancel its pending notifications when it is marked dead. Marking a plant alive again SHALL resume normal reconciliation for it.

#### Scenario: Marking dead cancels reminders
- **WHEN** a plant with pending reminders is marked dead
- **THEN** its pending notifications are cancelled and no new ones are scheduled

#### Scenario: Marking alive resumes reminders
- **WHEN** a dead plant is marked alive and reconciliation runs
- **THEN** reminders are scheduled for it as for any alive plant with enabled rules
