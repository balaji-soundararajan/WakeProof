import 'package:intl/intl.dart';

import '../domain/alarm.dart';

/// Human-readable summary of when this alarm will next fire.
String describeNextOccurrence(Alarm alarm, DateTime now) {
  final next = nextOccurrenceForAlarm(alarm, now);
  if (next == null) {
    return 'Alarm is off';
  }

  final timeLabel = DateFormat('h:mm a').format(next);
  final dateLabel = DateFormat('EEE, MMM d').format(next);
  final isToday =
      next.year == now.year && next.month == now.month && next.day == now.day;

  if (isToday) {
    return 'Rings today at $timeLabel';
  }

  if (alarm.repeatDays.isEmpty) {
    return 'Rings $dateLabel at $timeLabel (one-time)';
  }

  if (!alarm.repeatDays.contains(now.weekday)) {
    const weekdayNames = {
      1: 'Monday',
      2: 'Tuesday',
      3: 'Wednesday',
      4: 'Thursday',
      5: 'Friday',
      6: 'Saturday',
      7: 'Sunday',
    };
    final todayName = weekdayNames[now.weekday] ?? 'today';
    return 'Rings $dateLabel at $timeLabel (not today — $todayName is off)';
  }

  return 'Rings $dateLabel at $timeLabel';
}

DateTime? nextOccurrenceForAlarm(Alarm alarm, DateTime now) {
  if (!alarm.enabled) {
    return null;
  }

  final scheduledToday = DateTime(
    now.year,
    now.month,
    now.day,
    alarm.hour,
    alarm.minute,
  );

  if (alarm.repeatDays.isEmpty) {
    // Once alarm: only fire if the scheduled time is still in the future.
    // Return null when it has passed so the alarm shows as off, not
    // "Rings tomorrow".
    return scheduledToday.isAfter(now) ? scheduledToday : null;
  }

  for (var offset = 0; offset < 7; offset++) {
    final candidate = scheduledToday.add(Duration(days: offset));
    if (!alarm.repeatDays.contains(candidate.weekday)) {
      continue;
    }
    if (offset == 0 && !candidate.isAfter(now)) {
      continue;
    }
    return candidate;
  }

  return scheduledToday.add(const Duration(days: 7));
}
