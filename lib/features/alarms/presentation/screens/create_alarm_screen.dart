// This file is kept for backward compatibility.
// The CreateAlarmScreen has been refactored into AlarmFormScreen.
// Use AlarmFormScreen(alarm: null) for create mode.
export 'alarm_form_screen.dart' show AlarmFormScreen;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'alarm_form_screen.dart';

/// @deprecated Use [AlarmFormScreen] instead.
/// This class is kept for backward compatibility during the migration.
class CreateAlarmScreen extends ConsumerStatefulWidget {
  const CreateAlarmScreen({super.key});

  @override
  ConsumerState<CreateAlarmScreen> createState() => _CreateAlarmScreenState();
}

class _CreateAlarmScreenState extends ConsumerState<CreateAlarmScreen> {
  @override
  Widget build(BuildContext context) {
    return const AlarmFormScreen();
  }
}
