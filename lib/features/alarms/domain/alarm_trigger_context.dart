class AlarmTriggerContext {
  const AlarmTriggerContext({
    required this.alarmId,
    required this.label,
    required this.scheduledAt,
    required this.triggeredAt,
    required this.platform,
  });

  final String alarmId;
  final String label;
  final DateTime scheduledAt;
  final DateTime triggeredAt;
  final String platform;

  Map<String, dynamic> toMap() {
    return {
      'alarmId': alarmId,
      'label': label,
      'scheduledAt': scheduledAt.toIso8601String(),
      'triggeredAt': triggeredAt.toIso8601String(),
      'platform': platform,
    };
  }

  factory AlarmTriggerContext.fromMap(Map<dynamic, dynamic> map) {
    final alarmId = map['alarmId'];
    final label = map['label'];
    final scheduledAt = map['scheduledAt'];
    final triggeredAt = map['triggeredAt'];
    final platform = map['platform'];

    if (alarmId == null || label == null || scheduledAt == null || triggeredAt == null) {
      throw ArgumentError('Missing required fields in AlarmTriggerContext map');
    }

    return AlarmTriggerContext(
      alarmId: alarmId as String,
      label: label as String,
      scheduledAt: DateTime.parse(scheduledAt as String),
      triggeredAt: DateTime.parse(triggeredAt as String),
      platform: platform as String? ?? 'unknown',
    );
  }
}
