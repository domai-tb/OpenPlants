## ADDED Requirements

### Requirement: Preset rules do not schedule reminders

The system SHALL create every species-derived preset care rule with `reminderEnabled` false and with no reminder time or weekdays. Creating a plant with a known species SHALL NOT create any pending local notification.

#### Scenario: New plant with known species schedules no reminders

- **WHEN** a user creates a plant whose species matches the species library
- **THEN** the plant receives preset care rules and no pending local notification exists for any of them

#### Scenario: Enabling a reminder on a preset rule schedules one

- **WHEN** the user turns on the reminder for a preset rule and sets a valid reminder time and weekdays
- **THEN** the system schedules a pending notification for that rule

#### Scenario: Disabling a preset reminder removes the notification

- **WHEN** the user turns off the reminder for a preset rule that had a pending notification
- **THEN** the system cancels that pending notification
