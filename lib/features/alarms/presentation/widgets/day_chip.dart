import 'package:flutter/material.dart';

/// A styled day-of-week chip that toggles between selected and unselected states.
///
/// Selected: filled orange background, white text, circular shape, no icon.
/// Unselected: transparent background, 1px white24 border, on-surface text, no icon.
/// Minimum tap target: 48×48dp for accessibility compliance.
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      width: 48,
      height: 48,
      child: Material(
        color: selected ? const Color(0xFFF97316) : Colors.transparent,
        shape: selected
            ? const CircleBorder()
            : const CircleBorder(side: BorderSide(color: Colors.white24)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: selected ? Colors.white : theme.colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
