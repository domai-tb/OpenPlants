## MODIFIED Requirements

### Requirement: Local care notifications are scheduled from enabled care rules

The system SHALL schedule notifications from built-in and user-defined care rules using each rule's interval and reminder settings. A rule SHALL produce an OS notification only when `isEnabled` and `reminderEnabled` are true, its reminder has a valid time and weekday, and global and category switches allow delivery. A built-in task with a disabled reminder SHALL have no pending notification; one without a rule SHALL use default reminder settings.

#### Scenario: Enabled reminder with valid time and days schedules notification

- **WHEN** a plant has an enabled custom care rule for watering with interval 7 days, reminder at 09:00 on monday and thursday, and global notifications are enabled
- **THEN** the system schedules a local notification for the next matching occurrence for that rule

#### Scenario: Disabled rule or disabled reminder does not schedule

- **WHEN** a rule has `isEnabled` false or `reminderEnabled` false
- **THEN** the system does not keep a pending notification for that rule and cancels any previously scheduled one

#### Scenario: Built-in task with a disabled reminder does not schedule

- **WHEN** a plant has a built-in watering rule with `isEnabled` true and `reminderEnabled` false, and the watering task is due
- **THEN** the system keeps no pending notification for that plant's watering task and cancels any previously scheduled one

#### Scenario: Built-in task without a rule uses the default reminder

- **WHEN** a plant has a due built-in task and no rule exists for that task type
- **THEN** the system schedules the reminder using the default reminder time and weekdays

#### Scenario: Built-in reminder is restored after being disabled

- **WHEN** the user enables `reminderEnabled` again on a previously disabled built-in rule with a valid reminder time and weekdays
- **THEN** the system schedules a pending notification for the next matching occurrence

#### Scenario: Reminder with missing time or days is ignored

- **WHEN** a rule has `reminderEnabled` true but `reminderTime` or `reminderDays` is null or invalid
- **THEN** the system does not schedule a notification for that rule and reports no pending notification for it

## ADDED Requirements

### Requirement: Notification setup works on every supported Android version

The system SHALL initialize local notification scheduling with Android resource identifiers that resolve on every Android version the app supports, including API 26 and API 27. The system SHALL NOT disable, skip, or fail local reminders because a notification resource identifier could not be resolved.

#### Scenario: Reminder is delivered on Android 8.0

- **WHEN** the app runs on an Android 8.0 (API 26) device with a due, eligible reminder
- **THEN** the system initializes notifications and delivers the reminder

#### Scenario: Reminder is delivered on Android 8.1

- **WHEN** the app runs on an Android 8.1 (API 27) device with a due, eligible reminder
- **THEN** the system initializes notifications and delivers the reminder
