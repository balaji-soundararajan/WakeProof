# Implementation Plan: Alarm Edit & UI Polish

## Overview

This plan implements three improvements: (1) edit existing alarms via a unified AlarmFormScreen, (2) change default repeat days to empty set, and (3) extract a styled DayChip widget. Tasks are ordered so foundational pieces (DayChip widget, form screen refactor) land first, then routing and controller logic wire everything together.

## Tasks

- [x] 1. Extract DayChip widget and update default repeat days
  - [x] 1.1 Create the DayChip stateless widget
    - Create `lib/features/alarms/presentation/widgets/day_chip.dart`
    - Implement `DayChip` with `label`, `selected`, and `onTap` parameters
    - Selected state: filled `Color(0xFFF97316)` background, white text, no icon, circular shape
    - Unselected state: transparent background, 1px `Colors.white24` border, on-surface text, no icon
    - Minimum tap target: 48×48dp using `SizedBox` or `ConstrainedBox`
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.6_

  - [x] 1.2 Write property test for DayChip styling correctness
    - **Property 3: DayChip styling correctness**
    - **Validates: Requirements 3.1, 3.2, 3.3**
    - Generate all 7 days × 2 states, render DayChip, assert correct colors/border/no icon

  - [x] 1.3 Write property test for DayChip minimum tap target
    - **Property 4: DayChip minimum tap target**
    - **Validates: Requirements 3.6**
    - Render DayChip for each day in each state, measure tap target, assert ≥ 48×48dp

  - [x] 1.4 Change default repeat days to empty set
    - In `CreateAlarmScreen`, change `final Set<int> _repeatDays = {1, 2, 3, 4, 5}` to `final Set<int> _repeatDays = {}`
    - _Requirements: 2.1, 2.2_

  - [x] 1.5 Replace FilterChip with DayChip in CreateAlarmScreen
    - Replace the `FilterChip` widgets in the repeat days `Wrap` with the new `DayChip` widget
    - Ensure toggle behavior is preserved
    - _Requirements: 3.4, 3.5_

- [x] 2. Checkpoint - Verify DayChip and default repeat days
  - Ensure all tests pass, ask the user if questions arise.

- [x] 3. Refactor CreateAlarmScreen into AlarmFormScreen with edit support
  - [x] 3.1 Create AlarmFormScreen with create/edit modes
    - Rename/refactor `create_alarm_screen.dart` into `lib/features/alarms/presentation/screens/alarm_form_screen.dart`
    - Add optional `Alarm?` parameter: null = create mode, non-null = edit mode
    - Edit mode: pre-populate time, label, repeat days, difficulty from the passed alarm
    - Edit mode: AppBar title = "Edit Alarm"; Create mode: AppBar title = "Create Alarm"
    - Add `maxLength: 50` to the label `TextField`
    - Use `DayChip` widget for repeat days in both modes
    - _Requirements: 1.1, 1.2, 1.5, 1.7, 3.5_

  - [x] 3.2 Add updateAlarm method to AlarmListController
    - Add `updateAlarm(Alarm original, Alarm updated)` method
    - Persist via `repository.saveAlarm(updated)`
    - Compare `hour`, `minute`, and `repeatDays` between original and updated
    - If enabled and time/days changed: `scheduler.cancelAlarm` then `scheduler.scheduleAlarm`
    - Handle `PlatformException` with code `EXACT_ALARM_DENIED` by opening settings
    - Invalidate `nextAlarmProvider` and refresh state
    - _Requirements: 1.2, 1.3_

  - [x] 3.3 Write property test for identity preservation during update
    - **Property 1: Identity preservation during alarm update**
    - **Validates: Requirements 1.2**
    - Generate random Alarm + random modifications, run update logic, assert id/enabled/createdAt preserved

  - [x] 3.4 Write property test for conditional reschedule
    - **Property 2: Conditional reschedule on time or days change**
    - **Validates: Requirements 1.3**
    - Generate random alarm pairs (some with changed time/days, some without), mock scheduler, assert cancel+schedule called iff time/days differ

  - [x] 3.5 Wire save button to correct controller method
    - In AlarmFormScreen, save button calls `createAlarm` in create mode and `updateAlarm` in edit mode
    - On save failure: show `SnackBar` with error message, retain form state, do not navigate
    - On success: `context.pop()` to return to home
    - _Requirements: 1.4, 1.6, 2.3_

- [x] 4. Checkpoint - Verify AlarmFormScreen and updateAlarm logic
  - Ensure all tests pass, ask the user if questions arise.

- [x] 5. Add edit route and wire navigation from HomeScreen
  - [x] 5.1 Add /edit-alarm route to AppRouter
    - Add `static const editAlarm = '/edit-alarm'` to `AppRoutes`
    - Add `GoRoute` that extracts `Alarm` from `state.extra` and passes to `AlarmFormScreen`
    - If `state.extra` is null, redirect to `HomeScreen` as defensive fallback
    - Update import from `CreateAlarmScreen` to `AlarmFormScreen`
    - Update `/create-alarm` route to use `AlarmFormScreen(alarm: null)`
    - _Requirements: 1.1_

  - [x] 5.2 Add onTap navigation to _AlarmTile on HomeScreen
    - Wrap the `Card`/`SwitchListTile` in `_AlarmTile` with a tap handler
    - On tap: `context.push(AppRoutes.editAlarm, extra: alarm)`
    - _Requirements: 1.1_

  - [x] 5.3 Write unit tests for edit navigation and save flow
    - Test tapping alarm tile navigates to edit route with correct alarm
    - Test home screen updates after save
    - Test back navigation discards changes
    - _Requirements: 1.1, 1.4, 1.5_

- [x] 6. Final checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation
- Property tests validate universal correctness properties from the design document
- Unit tests validate specific examples and edge cases
- The existing `saveAlarm` uses `ConflictAlgorithm.replace` so no DB migration is needed
- `DayChip` is shared between create and edit modes via the unified `AlarmFormScreen`

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "1.4"] },
    { "id": 1, "tasks": ["1.2", "1.3", "1.5"] },
    { "id": 2, "tasks": ["3.1", "3.2"] },
    { "id": 3, "tasks": ["3.3", "3.4", "3.5"] },
    { "id": 4, "tasks": ["5.1", "5.2"] },
    { "id": 5, "tasks": ["5.3"] }
  ]
}
```
