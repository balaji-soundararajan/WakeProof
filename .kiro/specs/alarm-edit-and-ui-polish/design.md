# Design Document: Alarm Edit & UI Polish

## Overview

This feature adds three improvements to the WakeProof alarm app:

1. **Edit Existing Alarm** — Users can tap an alarm tile on the home screen to navigate to an editor pre-populated with the alarm's current data, modify properties, and save updates while preserving the original alarm identity.
2. **Default Repeat Days** — New alarms start with no repeat days selected (empty set) instead of Mon–Fri, making one-time alarms the default.
3. **Day Chip Visual Styling** — Replace the default `FilterChip` checkmark with a filled/colored background for selected state and a transparent bordered chip for unselected state, with 48×48dp minimum tap targets.

All three changes are scoped to the alarm feature module and share the day-chip widget between create and edit screens.

## Architecture

The feature follows the existing layered architecture:

```
Presentation → Domain → Data
```

### Key Architectural Decisions

1. **Unified Alarm Form Screen** — Rather than creating a completely separate `EditAlarmScreen`, we refactor `CreateAlarmScreen` into a reusable `AlarmFormScreen` that operates in two modes: *create* (no alarm passed) and *edit* (existing alarm passed via route extra). This avoids duplicating form logic and guarantees consistent styling (Requirement 3.5).

2. **Route with Extra** — The edit route `/edit-alarm` receives the `Alarm` object via GoRouter's `extra` parameter. This avoids an extra DB fetch and keeps the navigation simple.

3. **Shared DayChip Widget** — Extract the day chip into a standalone `DayChip` widget used by both create and edit modes, ensuring identical styling (Requirement 3.5).

4. **AlarmListController.updateAlarm** — Add an `updateAlarm` method to the existing `AlarmListController` that handles save + conditional reschedule logic.

```mermaid
graph TD
    A[HomeScreen] -->|tap tile| B[AlarmFormScreen - edit mode]
    A -->|tap Add Alarm| C[AlarmFormScreen - create mode]
    B -->|save| D[AlarmListController.updateAlarm]
    C -->|save| E[AlarmListController.createAlarm]
    D --> F[AlarmRepository.saveAlarm]
    D --> G[AlarmScheduler.cancelAlarm + scheduleAlarm]
    E --> F
    E --> G
```

## Components and Interfaces

### 1. AlarmFormScreen (Presentation)

A `ConsumerStatefulWidget` that replaces the current `CreateAlarmScreen`.

| Parameter | Type | Description |
|-----------|------|-------------|
| `alarm` | `Alarm?` | If non-null, the screen operates in edit mode pre-populated with this alarm's data. If null, create mode with defaults. |

**Behavior:**
- Edit mode: AppBar title = "Edit Alarm", fields pre-populated, save calls `updateAlarm`
- Create mode: AppBar title = "Create Alarm", empty repeat days, save calls `createAlarm`
- Label field limited to 50 characters via `maxLength` on `TextField`
- On save failure: shows `SnackBar` error, retains form state

### 2. DayChip Widget (Presentation)

A stateless widget encapsulating the styled day selector.

```dart
class DayChip extends StatelessWidget {
  const DayChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
}
```

**Visual spec:**
- Selected: filled background `Color(0xFFF97316)` (primary/orange), white text, no icon, circular shape
- Unselected: transparent background, 1px border `Colors.white24`, on-surface text color, no icon
- Minimum size: 48×48dp (meets WCAG tap target)
- Shape: `CircleBorder` or `StadiumBorder` depending on label width

### 3. AppRouter Update (Core)

Add a new route:

```dart
static const editAlarm = '/edit-alarm';
```

Route definition passes `Alarm` via `state.extra`:

```dart
GoRoute(
  path: AppRoutes.editAlarm,
  builder: (context, state) {
    final alarm = state.extra as Alarm;
    return AlarmFormScreen(alarm: alarm);
  },
),
```

### 4. AlarmListController.updateAlarm (Presentation/Provider)

```dart
Future<void> updateAlarm(Alarm original, Alarm updated) async {
  final repository = ref.read(alarmRepositoryProvider);
  final scheduler = ref.read(alarmSchedulerProvider);

  await repository.saveAlarm(updated);

  final timeChanged = original.hour != updated.hour || original.minute != updated.minute;
  final daysChanged = !_listEquals(original.repeatDays, updated.repeatDays);

  if (updated.enabled && (timeChanged || daysChanged)) {
    await scheduler.cancelAlarm(original.id);
    await scheduler.scheduleAlarm(updated);
  }

  ref.invalidate(nextAlarmProvider);
  state = AsyncData(await repository.getAlarms());
}
```

### 5. HomeScreen._AlarmTile Update

Add an `onTap` handler to the `Card` or `ListTile` that navigates to the edit route:

```dart
onTap: () => context.push(AppRoutes.editAlarm, extra: alarm),
```

## Data Models

No new data models are required. The existing `Alarm` model with its `copyWith` method is sufficient for both create and edit flows.

### Alarm (existing, unchanged)

| Field | Type | Notes |
|-------|------|-------|
| id | String | Preserved during edit |
| hour | int | 0–23 |
| minute | int | 0–59 |
| repeatDays | List\<int\> | 1=Mon..7=Sun, empty = one-time |
| label | String | Max 50 chars (enforced at UI) |
| enabled | bool | Preserved during edit |
| difficulty | AlarmDifficulty | Preserved during edit |
| createdAt | DateTime | Preserved during edit |

### SQLite Schema (existing, unchanged)

The `saveAlarm` method already uses `ConflictAlgorithm.replace`, so updating an alarm with the same `id` performs an upsert — no migration needed.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Identity preservation during alarm update

*For any* existing alarm and *for any* set of valid modifications (changed time, label, or repeat days), when the update is saved, the resulting persisted alarm SHALL have the same `id`, `enabled` state, and `createdAt` value as the original alarm.

**Validates: Requirements 1.2**

### Property 2: Conditional reschedule on time or days change

*For any* enabled alarm and *for any* update, the alarm scheduler SHALL be invoked (cancel + schedule) if and only if the updated alarm's `hour`, `minute`, or `repeatDays` differ from the original. If none of those fields changed, the scheduler SHALL NOT be called.

**Validates: Requirements 1.3**

### Property 3: DayChip styling correctness

*For any* day of the week (1–7) and *for any* selection state (selected or unselected):
- If selected: the chip SHALL have a filled background matching the primary theme color (`0xFFF97316`), white label text, and no leading icon.
- If unselected: the chip SHALL have a transparent background, a 1px solid border, on-surface label text color, and no leading icon.

**Validates: Requirements 3.1, 3.2, 3.3**

### Property 4: DayChip minimum tap target

*For any* rendered DayChip widget, regardless of selection state or label content, the widget's tap target size SHALL be at least 48×48 density-independent pixels.

**Validates: Requirements 3.6**

## Error Handling

| Scenario | Handling |
|----------|----------|
| Repository fails on save (edit) | Show `SnackBar` with "Failed to save alarm" message. Retain all form field values so the user can retry. Do not navigate away. |
| Repository fails on save (create) | Same as above — show error, retain form state. |
| Scheduler fails on reschedule | If `PlatformException` with code `EXACT_ALARM_DENIED`, open exact alarm settings. For other errors, show `SnackBar` with "Failed to schedule alarm" and still persist the alarm (it will be rescheduled on next app launch). |
| Route extra is null on edit route | Redirect to HomeScreen (defensive fallback, same pattern as ringing/verification routes). |
| Label exceeds 50 characters | `TextField` with `maxLength: 50` prevents input beyond limit. No error message needed — standard Material counter behavior. |

## Testing Strategy

### Unit Tests (Example-Based)

| Test | Validates |
|------|-----------|
| Tapping alarm tile navigates to edit route with correct alarm | Req 1.1 |
| Home screen updates after save | Req 1.4 |
| Back navigation discards changes | Req 1.5 |
| Save failure shows error and retains form | Req 1.6, 2.3 |
| Label field limited to 50 characters | Req 1.7 |
| Create screen opens with all days unselected | Req 2.1 |
| Saving with no days produces empty repeatDays | Req 2.2 |
| Day chip toggles on tap | Req 3.4 |
| Both screens use same DayChip widget | Req 3.5 |

### Property-Based Tests

Property-based tests use the `dart_check` or `glados` library (Dart PBT libraries) with a minimum of 100 iterations per property.

| Property | Test Description | Tag |
|----------|-----------------|-----|
| Property 1 | Generate random Alarm + random modifications, run update logic, assert id/enabled/createdAt preserved | Feature: alarm-edit-and-ui-polish, Property 1: Identity preservation during alarm update |
| Property 2 | Generate random alarm pairs (some with changed time/days, some without), mock scheduler, assert cancel+schedule called iff time/days differ | Feature: alarm-edit-and-ui-polish, Property 2: Conditional reschedule on time or days change |
| Property 3 | Generate all 7 days × 2 states, render DayChip widget, assert correct colors/border/no icon | Feature: alarm-edit-and-ui-polish, Property 3: DayChip styling correctness |
| Property 4 | Render DayChip for each day in each state, measure tap target, assert ≥ 48×48dp | Feature: alarm-edit-and-ui-polish, Property 4: DayChip minimum tap target |

### Integration Tests

| Test | Validates |
|------|-----------|
| Full edit flow: tap tile → modify → save → verify home screen updated | Req 1.1–1.4 |
| Full create flow with empty repeat days → verify one-time alarm scheduled | Req 2.1–2.2 |

### Test Configuration

- PBT library: `glados` (Dart property-based testing, supports custom generators)
- Minimum iterations: 100 per property test
- Each property test tagged with: `Feature: alarm-edit-and-ui-polish, Property {N}: {title}`
- Widget tests use `flutter_test` with `WidgetTester`
- Mocking: `mocktail` for repository and scheduler mocks

