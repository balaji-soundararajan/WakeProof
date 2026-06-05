import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/app_router.dart';
import '../../data/alarm_schedule_calculator.dart';
import '../../domain/alarm.dart';
import '../providers/alarm_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alarms = ref.watch(alarmListControllerProvider);
    final nextAlarm = ref.watch(nextAlarmProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(alarmListControllerProvider.notifier).refresh(),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text('WakeProof', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'The alarm only stops when you prove you are awake.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: nextAlarm.when(
                    data: (alarm) {
                      if (alarm == null) {
                        return _HeroBlock.empty(theme);
                      }
                      final now = DateTime.now();
                      final nextTime = nextOccurrenceForAlarm(alarm, now)!;
                      return _HeroBlock(
                        headline: DateFormat('h:mm a').format(nextTime),
                        subtitle:
                            '${alarm.label} • ${describeNextOccurrence(alarm, now)}',
                      );
                    },
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, _) =>
                        _HeroBlock(headline: 'No alarm', subtitle: '$error'),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                key: const Key('home_add_alarm_button'),
                onPressed: () => context.push(AppRoutes.createAlarm),
                icon: const Icon(Icons.add_alarm),
                label: const Text('Add Alarm'),
              ),
              const SizedBox(height: 24),
              alarms.when(
                data: (alarmList) {
                  if (alarmList.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No alarms yet. Start with one reliable wake-up flow.',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: alarmList
                        .map(
                          (alarm) => Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _AlarmTile(alarm: alarm),
                          ),
                        )
                        .toList(),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text('$error'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroBlock extends StatelessWidget {
  const _HeroBlock({required this.headline, required this.subtitle})
    : _theme = null;

  const _HeroBlock.empty(ThemeData theme)
    : headline = 'No alarm set',
      subtitle = 'Create your first wake check.',
      _theme = theme;

  final String headline;
  final String subtitle;
  final ThemeData? _theme;

  @override
  Widget build(BuildContext context) {
    final theme = _theme ?? Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Next alarm', style: theme.textTheme.bodyMedium),
        const SizedBox(height: 16),
        Text(headline, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(subtitle, style: theme.textTheme.bodyLarge),
      ],
    );
  }
}

class _AlarmTile extends ConsumerWidget {
  const _AlarmTile({required this.alarm});

  final Alarm alarm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: ValueKey('alarm_tile_${alarm.id}'),
        onTap: () => context.push(AppRoutes.editAlarm, extra: alarm),
        leading: IconButton(
          key: ValueKey('alarm_delete_${alarm.id}'),
          icon: const Icon(Icons.delete_outline),
          tooltip: 'Delete alarm',
          onPressed: () => _showDeleteDialog(context, ref, alarm),
        ),
        title: Text(
          _formatTime(alarm),
          style: theme.textTheme.titleLarge,
        ),
        subtitle: Text('${alarm.label} • ${_repeatText(alarm.repeatDays)}'),
        trailing: Switch(
          key: ValueKey('alarm_toggle_${alarm.id}'),
          value: alarm.enabled,
          onChanged: (value) {
            ref
                .read(alarmListControllerProvider.notifier)
                .setEnabled(alarm, value);
          },
        ),
      ),
    );
  }

  static String _formatTime(Alarm alarm) {
    return DateFormat(
      'h:mm a',
    ).format(DateTime(2024, 1, 1, alarm.hour, alarm.minute));
  }

  Future<void> _showDeleteDialog(
    BuildContext context,
    WidgetRef ref,
    Alarm alarm,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Alarm'),
        content: Text('Delete "${alarm.label}" at ${_formatTime(alarm)}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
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

  String _repeatText(List<int> repeatDays) {
    if (repeatDays.isEmpty) {
      return 'Once';
    }
    const names = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    return repeatDays.map((day) => names[day]!).join(', ');
  }
}
