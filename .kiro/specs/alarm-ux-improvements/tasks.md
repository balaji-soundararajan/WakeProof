# Implementation Plan: Alarm UX Improvements

## Overview

This plan implements three independent UX improvements: faster blink verification timing, alarm deletion with confirmation, and single-letter day abbreviations on the create alarm screen. Each improvement is self-contained and modifies existing feature modules without introducing new dependencies.

## Tasks

- [x] 1. Faster verification capture interval
  - [x] 1.1 Update verification timing constants and capture interval
    - Change `verificationSessionTimeout` from 25s to 15s in `lib/features/verification/presentation/providers/verification_controller.dart`
    - Change `verificationCaptureTimeout` from 8s to 5s
    - Change `Timer.periodic` duration in `initialize()` from 1400ms to 700ms
    - _Requirements: 1.1, 1.2, 1.4_

  - [x] 1.2 Write property tests for verification timing behavior
    - **Property 1: Session timeout transitions to failed state**
    - **Property 2: Capture timeout resets without failing session**
    - **Property 3: Verification success cancels periodic capture**
    - **Validates: Requirements 1.3, 1.4, 1.6**

- [x] 2. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [x] 3. Alarm deletion — data layer
  - [x] 3.1 Add `deleteAlarm` method to `AlarmRepository` interface
    - Add `Future<void> deleteAlarm(String id);` to `lib/features/alarms/domain/alarm_repository.dart`
    - _Requirements: 2.1_

  - [x] 3.2 Implement `deleteAlarm` in `SqliteAlarmRepository`
    - Add implementation that deletes the row from the `alarms` table by `id` in `lib/features/alarms/data/sqlite_alarm_repository.dart`
    - _Requirements: 2.1_

  - [x] 3.3 Write property test for alarm deletion round-trip
    - **Property 4: Alarm deletion round-trip**
    - **Validates: Requirements 2.1**

- [x] 4. Alarm deletion — controller and UI
  - [x] 4.1 Add `deleteAlarm` method to `AlarmListController`
    - Implement in `lib/features/alarms/presentation/providers/alarm_providers.dart`
    - Call `repository.deleteAlarm(alarm.id)`, then `scheduler.cancelAlarm(alarm.id)` in a try/catch (log scheduler errors silently)
    - Invalidate `nextAlarmProvider` and refresh state
    - Handle database errors by retaining the alarm in the list
    - _Requirements: 2.2, 2.3, 2.6, 2.7_

  - [x] 4.2 Write property tests for alarm deletion controller logic
    - **Property 5: Successful deletion removes alarm from controller state**
    - **Property 7: Database error retains alarm in list**
    - **Property 8: Scheduler error after DB success still removes alarm**
    - **Validates: Requirements 2.2, 2.3, 2.6, 2.7**

  - [x] 4.3 Add delete action and confirmation dialog to `HomeScreen`
    - Add a delete icon button or long-press action to `_AlarmTile` in `lib/features/alarms/presentation/screens/home_screen.dart`
    - Show `AlertDialog` with alarm label and formatted time, confirm and cancel buttons
    - On confirm, call `AlarmListController.deleteAlarm`; on failure show snackbar "Failed to delete alarm"
    - On cancel, dismiss dialog with no changes
    - _Requirements: 2.4, 2.5, 2.6_

  - [x] 4.4 Write unit test for confirmation dialog content
    - **Property 6: Confirmation dialog displays alarm identity**
    - Widget test verifying dialog shows alarm label and time, cancel dismisses without deletion
    - **Validates: Requirements 2.4, 2.5**

- [x] 5. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [x] 6. Single-letter day abbreviations
  - [x] 6.1 Update day chip display order and labels in `CreateAlarmScreen`
    - Change display order from `[1,2,3,4,5,6,7]` to `[7,1,2,3,4,5,6]` (Sunday-first) in `lib/features/alarms/presentation/screens/create_alarm_screen.dart`
    - Change `_weekdayLabel` to return single letters: `{1:'M', 2:'T', 3:'W', 4:'T', 5:'F', 6:'S', 7:'S'}`
    - Keep ISO 8601 day numbering for the underlying `_repeatDays` set
    - _Requirements: 3.1, 3.2, 3.3_

  - [x] 6.2 Write property test for day chip position-to-ISO mapping
    - **Property 9: Day chip selection maps to correct ISO day number**
    - **Validates: Requirements 3.2**

  - [x] 6.3 Verify home screen three-letter abbreviations remain unchanged
    - Confirm `_repeatText` in `home_screen.dart` still uses three-letter abbreviations (Mon, Tue, etc.) — no code change needed, just verification
    - _Requirements: 3.4_

  - [x] 6.4 Write property test for repeat days formatter
    - **Property 10: Repeat days formatted as three-letter abbreviations**
    - **Validates: Requirements 3.4**

- [x] 7. Final checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation
- Property tests validate universal correctness properties from the design document
- Unit tests validate specific examples and edge cases
- The three improvements are independent — verification, deletion, and day labels can be implemented in any order
- All property tests should use `glados` or `dart_check` with a minimum of 100 iterations

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "3.1"] },
    { "id": 1, "tasks": ["1.2", "3.2"] },
    { "id": 2, "tasks": ["3.3", "4.1", "6.1"] },
    { "id": 3, "tasks": ["4.2", "4.3", "6.2", "6.3"] },
    { "id": 4, "tasks": ["4.4", "6.4"] }
  ]
}
```
