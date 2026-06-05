# Design Document: Alarm UX Improvements

## Overview

This design covers three independent UX improvements to the WakeProof app:

1. **Faster Blink Verification** — Reduce the capture interval from 1400ms to 700ms and the session timeout from 25s to 15s, making the wake-check feel snappier.
2. **Alarm Deletion** — Add the ability to delete alarms via a confirmation dialog on the home screen, including database removal and native scheduler cancellation.
3. **Single-Letter Day Abbreviations** — Replace three-letter day labels (Mon, Tue…) on the create alarm screen with single-letter labels (S, M, T, W, T, F, S) in Sunday-first calendar order.

All three changes are scoped to existing feature modules and require no new dependencies or architectural changes.

## Architecture

The existing feature-based clean architecture remains unchanged:

```
lib/features/
├── alarms/
│   ├── data/          (SqliteAlarmRepository, PlatformAlarmClient)
│   ├── domain/        (Alarm, AlarmRepository, AlarmScheduler)
│   └── presentation/  (screens, providers)
└── verification/
    ├── data/          (PlatformVerificationEngine)
    ├── domain/        (VerificationState, VerificationEngine)
    └── presentation/  (providers/VerificationController)
```

```mermaid
graph TD
    subgraph Verification Feature
        VC[VerificationController] --> VE[VerificationEngine]
        VC --> Camera[CameraController]
    end

    subgraph Alarms Feature
        HS[HomeScreen] --> ALC[AlarmListController]
        CAS[CreateAlarmScreen] --> ALC
        ALC --> AR[AlarmRepository]
        ALC --> AS[AlarmScheduler]
        AR --> DB[(SQLite)]
        AS --> PC[PlatformAlarmClient]
    end
```

### Change 1: Faster Verification

Modify two constants in `verification_controller.dart`. The controller's existing timeout and timer-cancellation logic already handles the new values correctly — no structural changes needed.

### Change 2: Alarm Deletion

Add a `deleteAlarm(String id)` method to the repository interface and implementation, a `deleteAlarm(Alarm alarm)` method to `AlarmListController`, and a confirmation dialog triggered from `_AlarmTile` on the home screen.

### Change 3: Single-Letter Day Labels

Replace the `_weekdayLabel` helper in `CreateAlarmScreen` with a Sunday-first, single-letter mapping. The display order changes from `[1,2,3,4,5,6,7]` (Mon–Sun) to `[7,1,2,3,4,5,6]` (Sun–Sat). The underlying ISO 8601 day numbering (Mon=1, Sun=7) remains unchanged for storage and scheduling.

## Components and Interfaces

### Modified: `AlarmRepository` (interface)

```dart
abstract class AlarmRepository {
  Future<void> saveAlarm(Alarm alarm);
  Future<List<Alarm>> getAlarms();
  Future<Alarm?> getNextEnabledAlarm();
  Future<void> setAlarmEnabled(String id, bool enabled);
  Future<void> deleteAlarm(String id); // NEW
}
```

### Modified: `SqliteAlarmRepository`

```dart
@override
Future<void> deleteAlarm(String id) async {
  final db = await _appDatabase.database;
  await db.delete('alarms', where: 'id = ?', whereArgs: [id]);
}
```

### Modified: `AlarmListController`

```dart
Future<void> deleteAlarm(Alarm alarm) async {
  final repository = ref.read(alarmRepositoryProvider);
  final scheduler = ref.read(alarmSchedulerProvider);

  await repository.deleteAlarm(alarm.id);

  try {
    await scheduler.cancelAlarm(alarm.id);
  } catch (e) {
    // Log but don't surface scheduler cancellation failures
    debugPrint('Failed to cancel scheduled alarm ${alarm.id}: $e');
  }

  ref.invalidate(nextAlarmProvider);
  state = AsyncData(await repository.getAlarms());
}
```

### Modified: `VerificationController` constants

```dart
const verificationSessionTimeout = Duration(seconds: 15);   // was 25
const verificationCaptureTimeout = Duration(seconds: 5);     // was 8
// Capture interval in initialize():
_captureTimer = Timer.periodic(
  const Duration(milliseconds: 700),  // was 1400
  (_) => unawaited(_captureAndAnalyze()),
);
```

### Modified: `HomeScreen` — `_AlarmTile`

Add a delete action (trailing icon or long-press) that shows a confirmation dialog:

```dart
Future<void> _showDeleteDialog(BuildContext context, WidgetRef ref, Alarm alarm) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete Alarm'),
      content: Text('Delete "${alarm.label}" at ${_formatTime(alarm)}?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
      ],
    ),
  );
  if (confirmed == true) {
    try {
      await ref.read(alarmListControllerProvider.notifier).deleteAlarm(alarm);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete alarm')),
        );
      }
    }
  }
}
```

### Modified: `CreateAlarmScreen` — day chip section

```dart
// Display order: Sunday first
final displayOrder = [7, 1, 2, 3, 4, 5, 6]; // ISO days in Sun-Sat order

Wrap(
  spacing: 8,
  runSpacing: 8,
  children: displayOrder.map((day) => FilterChip(
    label: Text(_weekdayLabel(day)),
    selected: _repeatDays.contains(day),
    onSelected: (_) {
      setState(() {
        if (_repeatDays.contains(day)) {
          _repeatDays.remove(day);
        } else {
          _repeatDays.add(day);
        }
      });
    },
  )).toList(),
),

String _weekdayLabel(int day) {
  const labels = {1: 'M', 2: 'T', 3: 'W', 4: 'T', 5: 'F', 6: 'S', 7: 'S'};
  return labels[day]!;
}
```

## Data Models

No changes to the `Alarm` data model or database schema. The `repeatDays` field continues to store ISO 8601 day numbers (1–7). The `deleteAlarm` operation uses the existing `id` column as the deletion key.

### Verification Constants (before → after)

| Constant | Current | New |
|----------|---------|-----|
| `verificationSessionTimeout` | 25 seconds | 15 seconds |
| `verificationCaptureTimeout` | 8 seconds | 5 seconds |
| Capture interval (Timer.periodic) | 1400 ms | 700 ms |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Session timeout transitions to failed state

*For any* active verification session where the snapshot has not yet passed, when the elapsed time exceeds the session timeout duration, the controller SHALL transition the snapshot phase to `failed` and set `isAnalyzing` to false.

**Validates: Requirements 1.3**

### Property 2: Capture timeout resets without failing session

*For any* active verification session in a non-terminal state (not passed, not failed), when a single capture/analysis operation times out, the controller SHALL reset `isAnalyzing` to false and leave the session phase unchanged (not failed), allowing subsequent captures to proceed.

**Validates: Requirements 1.4**

### Property 3: Verification success cancels periodic capture

*For any* active verification session, when the verification snapshot transitions to `passed`, the controller SHALL have cancelled the capture timer (no further captures occur after success).

**Validates: Requirements 1.6**

### Property 4: Alarm deletion round-trip

*For any* valid alarm that has been saved to the repository, calling `deleteAlarm` with that alarm's ID SHALL result in the alarm no longer being returned by `getAlarms()`.

**Validates: Requirements 2.1**

### Property 5: Successful deletion removes alarm from controller state

*For any* alarm present in the alarm list, when `AlarmListController.deleteAlarm` completes successfully, the resulting state SHALL not contain that alarm, and `cancelAlarm` SHALL have been invoked with the alarm's ID.

**Validates: Requirements 2.2, 2.3**

### Property 6: Confirmation dialog displays alarm identity

*For any* alarm with a non-empty label and valid hour/minute, when the delete action is triggered, the confirmation dialog content SHALL contain the alarm's label and its formatted time string.

**Validates: Requirements 2.4**

### Property 7: Database error retains alarm in list

*For any* alarm in the list, if the repository's `deleteAlarm` throws an exception, the alarm SHALL remain in the controller's state list unchanged.

**Validates: Requirements 2.6**

### Property 8: Scheduler error after DB success still removes alarm

*For any* alarm in the list, if `deleteAlarm` succeeds in the repository but `cancelAlarm` throws an exception, the alarm SHALL still be removed from the controller's state list.

**Validates: Requirements 2.7**

### Property 9: Day chip selection maps to correct ISO day number

*For any* day chip at display position P (1–7 representing Sunday through Saturday), tapping that chip SHALL toggle the corresponding ISO 8601 day number in the repeat days set, where the mapping is: position 1→7, position 2→1, position 3→2, position 4→3, position 5→4, position 6→5, position 7→6.

**Validates: Requirements 3.2**

### Property 10: Repeat days formatted as three-letter abbreviations

*For any* non-empty subset of ISO 8601 day numbers (1–7), the home screen repeat text formatter SHALL produce a comma-separated string using only the abbreviations Mon, Tue, Wed, Thu, Fri, Sat, Sun corresponding to the days in the subset.

**Validates: Requirements 3.4**

## Error Handling

### Verification Errors

| Scenario | Handling |
|----------|----------|
| Camera unavailable mid-session | Cancel capture timer, mark session failed with "Camera unavailable" message |
| Single capture timeout (>5s) | Reset `isAnalyzing`, skip frame, continue with next interval |
| Session timeout (>15s) | Cancel capture timer, mark session failed with "Verification timed out" message |
| Unexpected engine error | Cancel all timers, mark session failed with error description |

### Alarm Deletion Errors

| Scenario | Handling |
|----------|----------|
| Database deletion fails | Retain alarm in list, show snackbar "Failed to delete alarm" |
| Scheduler cancellation fails (after DB success) | Remove alarm from list, log error silently — the alarm is already gone from DB |
| Dialog cancelled by user | No-op, alarm unchanged |

### Day Label Edge Cases

| Scenario | Handling |
|----------|----------|
| No days selected | Alarm treated as one-time; subtitle shows "Once" |
| All days selected | All 7 single-letter chips highlighted; subtitle shows all three-letter abbreviations |

## Testing Strategy

### Unit Tests

- **Verification constants**: Assert `verificationSessionTimeout == Duration(seconds: 15)`, capture interval is 700ms, capture timeout is 5s.
- **`SqliteAlarmRepository.deleteAlarm`**: Save an alarm, delete it, verify `getAlarms()` no longer contains it.
- **`AlarmListController.deleteAlarm`**: Mock repository and scheduler, verify both are called; test error paths (DB failure retains alarm, scheduler failure still removes).
- **`_weekdayLabel` mapping**: Verify each ISO day maps to the correct single letter.
- **Display order**: Verify the chip list renders in `[S, M, T, W, T, F, S]` order starting from Sunday.
- **`_repeatText` formatter**: Verify various day subsets produce correct three-letter comma-separated output.
- **Confirmation dialog**: Widget test verifying dialog shows label and time, cancel dismisses without deletion.

### Property-Based Tests

Property-based testing is appropriate for this feature because several acceptance criteria involve universal behaviors across varying inputs (random alarm states, random day selections, random verification states).

**Library**: `dart_check` (or `glados` for Dart property-based testing)

**Configuration**: Minimum 100 iterations per property test.

**Tag format**: `Feature: alarm-ux-improvements, Property {number}: {property_text}`

Properties to implement:
1. Session timeout → failed state (Property 1)
2. Capture timeout → isAnalyzing reset without session failure (Property 2)
3. Verification success → no further captures (Property 3)
4. Alarm save-then-delete round-trip (Property 4)
5. Successful deletion removes alarm from controller state (Property 5)
6. Dialog content contains alarm label and time (Property 6)
7. DB error retains alarm (Property 7)
8. Scheduler error still removes alarm (Property 8)
9. Day chip position → ISO day mapping (Property 9)
10. Repeat days → three-letter abbreviation format (Property 10)

### Integration Tests

- End-to-end alarm creation → deletion flow on device
- Verification session with real camera (manual QA)
- Platform channel alarm scheduling/cancellation round-trip
