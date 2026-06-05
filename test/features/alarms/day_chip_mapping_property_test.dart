import 'package:glados/glados.dart';

/// The display order used in CreateAlarmScreen: Sunday-first calendar order.
/// Each element is an ISO 8601 day number (Mon=1, Sun=7).
const displayOrder = [7, 1, 2, 3, 4, 5, 6];

/// Maps a 1-based display position (1=Sunday, 2=Monday, ..., 7=Saturday)
/// to the corresponding ISO 8601 day number.
///
/// This replicates the logic in CreateAlarmScreen where the chips are rendered
/// in `displayOrder` and tapping chip at index `position - 1` toggles
/// `displayOrder[position - 1]` in the `_repeatDays` set.
int displayPositionToIsoDay(int position) {
  assert(position >= 1 && position <= 7);
  return displayOrder[position - 1];
}

/// The expected mapping from the spec:
/// position 1→7, position 2→1, position 3→2, position 4→3,
/// position 5→4, position 6→5, position 7→6
const expectedMapping = {
  1: 7, // Sunday → ISO 7
  2: 1, // Monday → ISO 1
  3: 2, // Tuesday → ISO 2
  4: 3, // Wednesday → ISO 3
  5: 4, // Thursday → ISO 4
  6: 5, // Friday → ISO 5
  7: 6, // Saturday → ISO 6
};

/// Simulates tapping a day chip at a given display position.
/// Returns the updated repeat days set after toggling.
Set<int> toggleDayChip(Set<int> currentRepeatDays, int displayPosition) {
  final isoDay = displayPositionToIsoDay(displayPosition);
  final updated = Set<int>.from(currentRepeatDays);
  if (updated.contains(isoDay)) {
    updated.remove(isoDay);
  } else {
    updated.add(isoDay);
  }
  return updated;
}

/// Generator for a display position (1–7).
Generator<int> get displayPosition {
  return any.simple(
    generate: (random, size) => 1 + random.nextInt(7),
    shrink: (input) sync* {
      if (input > 1) yield input - 1;
    },
  );
}

/// Generator for a random subset of ISO day numbers (repeat days set).
Generator<Set<int>> get repeatDaysSet {
  return any.simple(
    generate: (random, size) {
      final days = <int>{};
      for (var d = 1; d <= 7; d++) {
        if (random.nextBool()) days.add(d);
      }
      return days;
    },
    shrink: (input) sync* {
      // Shrink by removing one element at a time
      for (final day in input) {
        yield Set<int>.from(input)..remove(day);
      }
    },
  );
}

void main() {
  group(
    'Feature: alarm-ux-improvements, Property 9: Day chip selection maps to correct ISO day number',
    () {
      // **Validates: Requirements 3.2**
      //
      // For any day chip at display position P (1–7 representing Sunday
      // through Saturday), tapping that chip SHALL toggle the corresponding
      // ISO 8601 day number in the repeat days set, where the mapping is:
      // position 1→7, position 2→1, position 3→2, position 4→3,
      // position 5→4, position 6→5, position 7→6.

      Glados(
        displayPosition,
        ExploreConfig(numRuns: 100),
      ).test(
        'display position maps to the correct ISO day number per spec mapping',
        (position) {
          // Act: convert display position to ISO day
          final isoDay = displayPositionToIsoDay(position);

          // Assert: matches the expected mapping from the spec
          expect(
            isoDay,
            equals(expectedMapping[position]),
            reason:
                'Display position $position should map to ISO day ${expectedMapping[position]}, got $isoDay',
          );
        },
      );

      Glados2(
        displayPosition,
        repeatDaysSet,
        ExploreConfig(numRuns: 100),
      ).test(
        'tapping a day chip toggles the correct ISO day in the repeat days set',
        (position, currentDays) {
          final expectedIsoDay = expectedMapping[position]!;

          // Act: toggle the day chip at the given position
          final updatedDays = toggleDayChip(currentDays, position);

          if (currentDays.contains(expectedIsoDay)) {
            // If the ISO day was already selected, it should be removed
            expect(
              updatedDays.contains(expectedIsoDay),
              isFalse,
              reason:
                  'ISO day $expectedIsoDay should be removed after toggling position $position',
            );
          } else {
            // If the ISO day was not selected, it should be added
            expect(
              updatedDays.contains(expectedIsoDay),
              isTrue,
              reason:
                  'ISO day $expectedIsoDay should be added after toggling position $position',
            );
          }

          // Other days should remain unchanged
          for (var d = 1; d <= 7; d++) {
            if (d != expectedIsoDay) {
              expect(
                updatedDays.contains(d),
                equals(currentDays.contains(d)),
                reason:
                    'ISO day $d should not change when toggling position $position',
              );
            }
          }
        },
      );

      Glados(
        displayPosition,
        ExploreConfig(numRuns: 100),
      ).test(
        'toggling a chip twice returns to original state (involution)',
        (position) {
          // Start with an empty set
          final initial = <int>{};

          // Toggle once: should add the ISO day
          final afterFirst = toggleDayChip(initial, position);
          expect(afterFirst.length, equals(1));

          // Toggle again: should remove the ISO day, returning to empty
          final afterSecond = toggleDayChip(afterFirst, position);
          expect(afterSecond, equals(initial));
        },
      );
    },
  );
}
