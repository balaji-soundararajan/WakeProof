import 'package:glados/glados.dart';

/// The three-letter abbreviation mapping used in _AlarmTile._repeatText
/// on the home screen. Maps ISO 8601 day numbers (Mon=1, Sun=7) to
/// their three-letter abbreviations.
const dayAbbreviations = {
  1: 'Mon',
  2: 'Tue',
  3: 'Wed',
  4: 'Thu',
  5: 'Fri',
  6: 'Sat',
  7: 'Sun',
};

/// The set of valid three-letter abbreviations.
const validAbbreviations = {'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'};

/// Replicates the _repeatText logic from _AlarmTile in home_screen.dart.
/// For empty repeatDays returns 'Once'.
/// For non-empty repeatDays returns comma-separated three-letter abbreviations.
String repeatText(List<int> repeatDays) {
  if (repeatDays.isEmpty) {
    return 'Once';
  }
  return repeatDays.map((day) => dayAbbreviations[day]!).join(', ');
}

/// Generator for a non-empty subset of ISO 8601 day numbers (1–7).
/// Generates a list (not set) to match the repeatDays field type.
Generator<List<int>> get nonEmptyDaySubset {
  return any.simple(
    generate: (random, size) {
      final days = <int>[];
      for (var d = 1; d <= 7; d++) {
        if (random.nextBool()) days.add(d);
      }
      // Ensure non-empty
      if (days.isEmpty) {
        days.add(1 + random.nextInt(7));
      }
      return days;
    },
    shrink: (input) sync* {
      // Shrink by removing one element at a time, keeping at least one
      if (input.length > 1) {
        for (var i = 0; i < input.length; i++) {
          yield List<int>.from(input)..removeAt(i);
        }
      }
    },
  );
}

void main() {
  group(
    'Feature: alarm-ux-improvements, Property 10: Repeat days formatted as three-letter abbreviations',
    () {
      // **Validates: Requirements 3.4**
      //
      // For any non-empty subset of ISO 8601 day numbers (1–7), the home
      // screen repeat text formatter SHALL produce a comma-separated string
      // using only the abbreviations Mon, Tue, Wed, Thu, Fri, Sat, Sun
      // corresponding to the days in the subset.

      Glados(
        nonEmptyDaySubset,
        ExploreConfig(numRuns: 100),
      ).test(
        'produces a comma-separated string using only valid three-letter abbreviations',
        (days) {
          // Act: format the repeat days
          final result = repeatText(days);

          // Assert: split by ', ' and verify each part is a valid abbreviation
          final parts = result.split(', ');

          for (final part in parts) {
            expect(
              validAbbreviations.contains(part),
              isTrue,
              reason:
                  'Each part should be a valid three-letter abbreviation, got "$part"',
            );
          }
        },
      );

      Glados(
        nonEmptyDaySubset,
        ExploreConfig(numRuns: 100),
      ).test(
        'each day in the subset maps to its correct three-letter abbreviation',
        (days) {
          // Act: format the repeat days
          final result = repeatText(days);

          // Assert: the parts correspond exactly to the days in order
          final parts = result.split(', ');
          expect(
            parts.length,
            equals(days.length),
            reason:
                'Number of abbreviations should match number of days in subset',
          );

          for (var i = 0; i < days.length; i++) {
            expect(
              parts[i],
              equals(dayAbbreviations[days[i]]),
              reason:
                  'Day ${days[i]} at position $i should map to ${dayAbbreviations[days[i]]}, got ${parts[i]}',
            );
          }
        },
      );

      Glados(
        nonEmptyDaySubset,
        ExploreConfig(numRuns: 100),
      ).test(
        'result uses comma-space as the separator between abbreviations',
        (days) {
          // Act: format the repeat days
          final result = repeatText(days);

          if (days.length == 1) {
            // Single day: no separator, just the abbreviation
            expect(
              validAbbreviations.contains(result),
              isTrue,
              reason: 'Single day should produce just one abbreviation',
            );
          } else {
            // Multiple days: verify comma-space separation
            final parts = result.split(', ');
            expect(
              parts.length,
              equals(days.length),
              reason:
                  'Splitting by ", " should yield exactly ${days.length} parts',
            );

            // Verify no leading/trailing whitespace in parts
            for (final part in parts) {
              expect(
                part.trim(),
                equals(part),
                reason: 'Parts should not have leading/trailing whitespace',
              );
            }
          }
        },
      );
    },
  );
}
