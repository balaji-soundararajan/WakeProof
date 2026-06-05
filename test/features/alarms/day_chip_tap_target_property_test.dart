import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' hide expect, group, test;
import 'package:wakeproof/features/alarms/presentation/widgets/day_chip.dart';

/// **Validates: Requirements 3.6**
///
/// Property 4: DayChip minimum tap target
/// For any rendered DayChip widget, regardless of selection state or label
/// content, the widget's tap target size SHALL be at least 48×48
/// density-independent pixels.

/// Day labels used in the app (Sunday-first calendar order).
const dayLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

/// Generator for a day label index (0–6).
Generator<int> get dayIndex {
  return any.simple(
    generate: (random, size) => random.nextInt(7),
    shrink: (input) sync* {
      if (input > 0) yield input - 1;
    },
  );
}

/// Generator for a boolean selection state.
Generator<bool> get selectionState {
  return any.simple(
    generate: (random, size) => random.nextBool(),
    shrink: (input) sync* {
      if (input) yield false;
    },
  );
}

void main() {
  group(
    'Feature: alarm-edit-and-ui-polish, Property 4: DayChip minimum tap target',
    () {
      // Property-based test using glados generators to produce random
      // (dayIndex, selectionState) pairs and flutter_test WidgetTester to
      // render and measure the DayChip tap target size.
      //
      // We use testWidgets with 100 iterations of glados-generated inputs
      // to verify the rendered widget meets the 48×48dp minimum tap target.
      testWidgets(
        'DayChip tap target is at least 48x48dp for any day and selection '
        'state (testing 100 inputs)',
        (WidgetTester tester) async {
          final random = Random(42);
          const numRuns = 100;

          for (var i = 0; i < numRuns; i++) {
            final size = 10 + i; // Increasing size per glados convention
            final dayIdxShrinkable = dayIndex(random, size);
            final selectedShrinkable = selectionState(random, size);

            final dayIdx = dayIdxShrinkable.value;
            final selected = selectedShrinkable.value;
            final label = dayLabels[dayIdx];

            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: Center(
                    child: DayChip(
                      label: label,
                      selected: selected,
                      onTap: () {},
                    ),
                  ),
                ),
              ),
            );

            final dayChipFinder = find.byType(DayChip);
            expect(dayChipFinder, findsOneWidget);

            final renderBox =
                tester.renderObject<RenderBox>(dayChipFinder);
            final tapTargetSize = renderBox.size;

            expect(
              tapTargetSize.width,
              greaterThanOrEqualTo(48.0),
              reason:
                  'Iteration $i: DayChip width (${tapTargetSize.width}) '
                  'should be >= 48dp for label "$label" selected=$selected',
            );
            expect(
              tapTargetSize.height,
              greaterThanOrEqualTo(48.0),
              reason:
                  'Iteration $i: DayChip height (${tapTargetSize.height}) '
                  'should be >= 48dp for label "$label" selected=$selected',
            );
          }
        },
      );

      // Glados-based structural property test verifying the widget is always
      // constructed correctly regardless of input combination.
      Glados2(
        dayIndex,
        selectionState,
        ExploreConfig(numRuns: 100),
      ).test(
        'DayChip widget is properly constructed for any day and selection state',
        (dayIdx, selected) {
          final label = dayLabels[dayIdx];

          final widget = DayChip(
            label: label,
            selected: selected,
            onTap: () {},
          );

          // Verify the widget is constructed with correct parameters
          expect(widget.label, equals(label));
          expect(widget.selected, equals(selected));
          expect(widget.onTap, isNotNull);
        },
      );
    },
  );
}
