# Requirements Document

## Introduction

This feature covers three UX improvements to the WakeProof alarm app: faster blink verification, alarm deletion capability, and compact day-of-week labels on the alarm creation screen. These changes address user friction in the verification flow, missing alarm management functionality, and visual density of the repeat-day selector.

## Glossary

- **Verification_Controller**: The Riverpod async notifier that manages the face verification session lifecycle, including camera initialization, frame capture scheduling, and result processing.
- **Verification_Engine**: The platform channel interface that processes captured frames to detect face presence, eye state, and blink events.
- **Alarm_Repository**: The data access layer responsible for persisting and retrieving alarm records from the SQLite database.
- **Alarm_List_Controller**: The Riverpod async notifier that manages the in-memory list of alarms and coordinates with the repository and scheduler.
- **Alarm_Scheduler**: The platform channel interface responsible for scheduling and cancelling native OS alarms.
- **Home_Screen**: The main screen displaying the list of saved alarms with enable/disable controls.
- **Create_Alarm_Screen**: The screen where users configure a new alarm's time, label, and repeat days.
- **Capture_Interval**: The time duration between consecutive frame captures during a verification session (currently 1400ms).
- **Session_Timeout**: The maximum duration allowed for a verification session before it is marked as failed (currently 25 seconds).

## Requirements

### Requirement 1: Faster Verification Capture Interval

**User Story:** As a user, I want the blink verification to detect my blink faster, so that I can dismiss the alarm without waiting too long.

#### Acceptance Criteria

1. WHILE a verification session is active, THE Verification_Controller SHALL capture frames at a Capture_Interval of 700 milliseconds.
2. WHILE a verification session is active, THE Verification_Controller SHALL maintain a Session_Timeout of 15 seconds.
3. WHEN the Session_Timeout elapses without successful verification, THE Verification_Controller SHALL mark the session as failed, cancel the capture timer, and display a message indicating the session timed out.
4. IF a frame capture or analysis operation exceeds 5 seconds, THEN THE Verification_Controller SHALL cancel that operation, reset the isAnalyzing state to false, and proceed with the next scheduled capture at the next Capture_Interval.
5. IF the camera becomes unavailable during an active verification session, THEN THE Verification_Controller SHALL cancel the capture timer, mark the session as failed, and display a message indicating camera unavailability.
6. WHEN verification succeeds during an active session, THE Verification_Controller SHALL cancel the capture timer and the Session_Timeout timer.

### Requirement 2: Alarm Deletion

**User Story:** As a user, I want to delete alarms I no longer need, so that my alarm list stays clean and manageable.

#### Acceptance Criteria

1. THE Alarm_Repository SHALL provide a method to delete an alarm by its identifier (the alarm's unique String id).
2. WHEN the user confirms the deletion in the confirmation dialog, THE Alarm_List_Controller SHALL remove the alarm from the database via the Alarm_Repository and cancel the scheduled native alarm via the Alarm_Scheduler.
3. WHEN an alarm is successfully deleted, THE Alarm_List_Controller SHALL refresh the alarm list and the next-alarm display so the deleted alarm is no longer visible.
4. WHEN the user initiates a delete action on an alarm, THE Home_Screen SHALL present a confirmation dialog containing the alarm label and time, with a confirm button and a cancel button.
5. IF the user selects the cancel button in the confirmation dialog, THEN THE Home_Screen SHALL dismiss the dialog and leave the alarm unchanged.
6. IF the deletion fails due to a database error, THEN THE Alarm_List_Controller SHALL retain the alarm in the list and display a snackbar with an error message indicating the deletion failed.
7. IF the Alarm_Scheduler fails to cancel the native alarm after a successful database deletion, THEN THE Alarm_List_Controller SHALL remove the alarm from the displayed list and log the scheduler error without surfacing it to the user.

### Requirement 3: Single-Letter Day Abbreviations

**User Story:** As a user, I want to see compact single-letter day labels on the alarm creation screen, so that the repeat-day selector is visually cleaner and easier to scan.

#### Acceptance Criteria

1. THE Create_Alarm_Screen SHALL display exactly 7 day chips in calendar order starting from Sunday, using single-letter abbreviations: S, M, T, W, T, F, S (positions 1–7 representing Sunday, Monday, Tuesday, Wednesday, Thursday, Friday, Saturday respectively).
2. WHEN a day chip is selected or deselected, THE Create_Alarm_Screen SHALL update the selected repeat days using the ISO 8601 day numbering (Monday = 1 through Sunday = 7).
3. IF no repeat days are selected, THEN THE Create_Alarm_Screen SHALL treat the alarm as a one-time alarm that rings only at the next occurrence of the configured time.
4. THE Home_Screen SHALL display three-letter day abbreviations (Mon, Tue, Wed, Thu, Fri, Sat, Sun) in the alarm tile subtitle for alarms with repeat days selected.
