import 'alarm_difficulty.dart';

class Alarm {
  const Alarm({
    required this.id,
    required this.hour,
    required this.minute,
    required this.repeatDays,
    required this.label,
    required this.enabled,
    required this.difficulty,
    required this.createdAt,
  });

  final String id;
  final int hour;
  final int minute;
  final List<int> repeatDays;
  final String label;
  final bool enabled;
  final AlarmDifficulty difficulty;
  final DateTime createdAt;

  Alarm copyWith({
    String? id,
    int? hour,
    int? minute,
    List<int>? repeatDays,
    String? label,
    bool? enabled,
    AlarmDifficulty? difficulty,
    DateTime? createdAt,
  }) {
    return Alarm(
      id: id ?? this.id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      repeatDays: repeatDays ?? this.repeatDays,
      label: label ?? this.label,
      enabled: enabled ?? this.enabled,
      difficulty: difficulty ?? this.difficulty,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'hour': hour,
      'minute': minute,
      'repeatDays': repeatDays,
      'label': label,
      'enabled': enabled,
      'difficulty': difficulty.name,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Alarm.fromMap(Map<String, dynamic> map) {
    return Alarm(
      id: map['id'] as String,
      hour: (map['hour'] as num).toInt(),
      minute: (map['minute'] as num).toInt(),
      repeatDays: (map['repeatDays'] as List<dynamic>).cast<int>(),
      label: map['label'] as String,
      enabled: map['enabled'] as bool,
      difficulty: AlarmDifficulty.values.byName(map['difficulty'] as String),
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }
}
