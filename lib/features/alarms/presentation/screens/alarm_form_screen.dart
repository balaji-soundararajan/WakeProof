import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/alarm_schedule_calculator.dart';
import '../../domain/alarm.dart';
import '../../domain/alarm_difficulty.dart';
import '../providers/alarm_providers.dart';
import '../widgets/day_chip.dart';

/// A unified alarm form screen that supports both create and edit modes.
///
/// When [alarm] is null, the screen operates in create mode with default values.
/// When [alarm] is non-null, the screen operates in edit mode pre-populated
/// with the alarm's current properties.
class AlarmFormScreen extends ConsumerStatefulWidget {
  const AlarmFormScreen({this.alarm, super.key});

  /// The alarm to edit. If null, the screen operates in create mode.
  final Alarm? alarm;

  @override
  ConsumerState<AlarmFormScreen> createState() => _AlarmFormScreenState();
}

class _AlarmFormScreenState extends ConsumerState<AlarmFormScreen> {
  late final TextEditingController _labelController;
  late TimeOfDay _time;
  late final Set<int> _repeatDays;
  late AlarmDifficulty _difficulty;
  bool _saving = false;

  /// Whether the screen is in edit mode (alarm was passed in).
  bool get _isEditMode => widget.alarm != null;

  @override
  void initState() {
    super.initState();
    if (_isEditMode) {
      final alarm = widget.alarm!;
      _labelController = TextEditingController(text: alarm.label);
      _time = TimeOfDay(hour: alarm.hour, minute: alarm.minute);
      _repeatDays = Set<int>.from(alarm.repeatDays);
      _difficulty = alarm.difficulty;
    } else {
      _labelController = TextEditingController(text: 'Wake up');
      _time = const TimeOfDay(hour: 6, minute: 30);
      _repeatDays = {};
      _difficulty = AlarmDifficulty.normal;
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(context: context, initialTime: _time);
    if (selected != null) {
      setState(() => _time = selected);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    if (_isEditMode) {
      await _saveEdit();
    } else {
      await _saveCreate();
    }
  }

  Future<void> _saveCreate() async {
    final alarm = Alarm(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      hour: _time.hour,
      minute: _time.minute,
      repeatDays: _repeatDays.toList()..sort(),
      label: _labelController.text.trim().isEmpty
          ? 'Wake up'
          : _labelController.text.trim(),
      enabled: true,
      difficulty: _difficulty,
      createdAt: DateTime.now(),
    );
    try {
      await ref.read(alarmListControllerProvider.notifier).createAlarm(alarm);
      if (mounted) {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save alarm: $e')),
        );
      }
    }
  }

  Future<void> _saveEdit() async {
    final original = widget.alarm!;
    final updated = original.copyWith(
      hour: _time.hour,
      minute: _time.minute,
      repeatDays: _repeatDays.toList()..sort(),
      label: _labelController.text.trim().isEmpty
          ? 'Wake up'
          : _labelController.text.trim(),
      difficulty: _difficulty,
      enabled: true,
    );
    try {
      await ref
          .read(alarmListControllerProvider.notifier)
          .updateAlarm(original, updated);
      if (mounted) {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save alarm: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeDisplay = DateFormat(
      'h:mm a',
    ).format(DateTime(2024, 1, 1, _time.hour, _time.minute));
    final previewAlarm = Alarm(
      id: _isEditMode ? widget.alarm!.id : 'preview',
      hour: _time.hour,
      minute: _time.minute,
      repeatDays: _repeatDays.toList()..sort(),
      label: _labelController.text.trim().isEmpty
          ? 'Wake up'
          : _labelController.text.trim(),
      enabled: true,
      difficulty: _difficulty,
      createdAt: _isEditMode ? widget.alarm!.createdAt : DateTime.now(),
    );
    final nextRingDescription = describeNextOccurrence(
      previewAlarm,
      DateTime.now(),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Edit Alarm' : 'Create Alarm'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Time', style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: _pickTime,
                    child: Text(
                      timeDisplay,
                      style: theme.textTheme.displaySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Card(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.event_available_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Next ring', style: theme.textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          nextRingDescription,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            key: const Key('alarm_form_label_field'),
            controller: _labelController,
            maxLength: 50,
            decoration: const InputDecoration(labelText: 'Label'),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Repeat days', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [7, 1, 2, 3, 4, 5, 6]
                        .map(
                          (day) => DayChip(
                            label: _weekdayLabel(day),
                            selected: _repeatDays.contains(day),
                            onTap: () {
                              setState(() {
                                if (_repeatDays.contains(day)) {
                                  _repeatDays.remove(day);
                                } else {
                                  _repeatDays.add(day);
                                }
                              });
                            },
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: ListTile(
              title: const Text('Difficulty'),
              subtitle: const Text('Normal • face present + blink check'),
              trailing: Text(_difficulty.label),
            ),
          ),
          const SizedBox(height: 28),
          FilledButton(
            key: const Key('alarm_form_save_button'),
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving...' : 'Save Alarm'),
          ),
        ],
      ),
    );
  }

  String _weekdayLabel(int day) {
    const labels = {1: 'M', 2: 'T', 3: 'W', 4: 'T', 5: 'F', 6: 'S', 7: 'S'};
    return labels[day]!;
  }
}
