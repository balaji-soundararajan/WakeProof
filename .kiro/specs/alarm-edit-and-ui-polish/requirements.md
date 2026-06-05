# Requirements Document

## Introduction

This feature adds alarm editing capability, adjusts the default repeat-day selection for new alarms, and improves the visual styling of day-selection chips in the WakeProof alarm clock app. Together these changes make the alarm management flow more complete and visually polished.

## Glossary

- **Alarm_Editor**: The screen that allows users to modify the properties of an existing alarm (time, label, repeat days, difficulty).
- **Create_Alarm_Screen**: The screen that allows users to create a new alarm with time, label, repeat days, and difficulty settings.
- **Day_Chip**: A selectable UI element representing a day of the week on the alarm creation or editing screen.
- **Home_Screen**: The main screen displaying the list of saved alarms with toggle and delete controls.
- **Alarm_Tile**: A card on the Home_Screen representing a single alarm with its time, label, repeat summary, and enable/disable toggle.
- **Alarm_Repository**: The persistence layer responsible for storing and retrieving alarm data.
- **Alarm_Scheduler**: The platform channel interface responsible for scheduling and cancelling native OS alarms.
- **Router**: The GoRouter-based navigation system that manages screen transitions.

## Requirements

### Requirement 1: Edit Existing Alarm

**User Story:** As a user, I want to edit an existing alarm, so that I can change its time, label, or repeat days without deleting and recreating it.

#### Acceptance Criteria

1. WHEN the user taps an Alarm_Tile on the Home_Screen, THE Router SHALL navigate to the Alarm_Editor pre-populated with the selected alarm's current properties (time, label, repeat days, difficulty).
2. WHEN the user modifies alarm properties and taps the save button on the Alarm_Editor, THE Alarm_Repository SHALL persist the updated alarm with the same identifier, enabled state, and createdAt value as the original alarm.
3. WHEN the user saves an edited alarm that has a changed time or repeat days, THE Alarm_Scheduler SHALL cancel the previously scheduled native alarm and schedule a new native alarm reflecting the updated time and repeat days.
4. WHEN the user saves an edited alarm, THE Home_Screen SHALL display the updated alarm properties in the corresponding Alarm_Tile within 1 second of the save completing.
5. WHEN the user taps the back button or system back gesture on the Alarm_Editor without saving, THE Router SHALL return to the Home_Screen without modifying the alarm.
6. IF the Alarm_Repository fails to persist the updated alarm, THEN THE Alarm_Editor SHALL display an error message indicating the save failed and SHALL retain the user's unsaved edits in the form fields.
7. WHEN the user enters a label in the Alarm_Editor, THE Alarm_Editor SHALL accept a maximum of 50 characters and prevent further input beyond that limit.

### Requirement 2: Default Repeat Days for New Alarm

**User Story:** As a user, I want no repeat days selected by default when creating a new alarm, so that I can set a one-time alarm without manually deselecting weekdays.

#### Acceptance Criteria

1. WHEN the Create_Alarm_Screen is opened for a new alarm, THE Create_Alarm_Screen SHALL display all 7 Day_Chips in the unselected state.
2. WHEN no Day_Chips are selected and the user saves the alarm, THE Alarm_Repository SHALL store the alarm with an empty repeat days list, and THE Create_Alarm_Screen SHALL treat the alarm as a one-time alarm that rings only at the next occurrence of the configured time.
3. IF the Alarm_Repository fails to persist the new alarm with an empty repeat days list, THEN THE Create_Alarm_Screen SHALL display an error message indicating the save failed and SHALL retain the user's entered alarm properties on screen.

### Requirement 3: Day Chip Visual Styling

**User Story:** As a user, I want selected days to be visually indicated with a filled/colored background rather than a checkmark, so that the selection state is clearer and more visually appealing.

#### Acceptance Criteria

1. WHEN a Day_Chip is in the selected state, THE Day_Chip SHALL display a filled background using the app's primary theme color and white label text with no leading icon.
2. WHEN a Day_Chip is in the unselected state, THE Day_Chip SHALL display a transparent background with a 1-pixel solid border and label text using the theme's default on-surface color.
3. THE Day_Chip SHALL NOT display a checkmark icon or any leading icon in either the selected or unselected state.
4. WHEN the user taps a Day_Chip, THE Day_Chip SHALL immediately toggle between selected and unselected visual states within the same rendered frame.
5. THE Day_Chip SHALL use identical styling properties (background color, border, label color, shape, and size) on both the Create_Alarm_Screen and the Alarm_Editor.
6. THE Day_Chip SHALL have a minimum tap target size of 48x48 density-independent pixels to meet accessibility guidelines.
