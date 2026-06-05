import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/routing/app_router.dart';
import '../../../alarms/presentation/providers/alarm_providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  bool _isRequesting = false;
  String? _message;

  Future<void> _continue() async {
    setState(() {
      _isRequesting = true;
      _message = null;
    });

    try {
      final permissions = await ref
          .read(permissionServiceProvider)
          .requestCorePermissions();

      if (!permissions.exactAlarmGranted) {
        await ref.read(platformAlarmClientProvider).openExactAlarmSettings();
      }

      if (!mounted) {
        return;
      }

      if (permissions.readyForHome) {
        context.go(AppRoutes.home);
      } else if (permissions.coreGranted && !permissions.exactAlarmGranted) {
        setState(() {
          _message =
              'Exact alarm access is required on Android so WakeProof can fire on time.';
        });
      } else {
        final cameraStatus = await Permission.camera.status;
        final notificationStatus = await Permission.notification.status;
        final blocked =
            cameraStatus.isPermanentlyDenied ||
            cameraStatus.isRestricted ||
            notificationStatus.isPermanentlyDenied ||
            notificationStatus.isRestricted;
        setState(() {
          _message = blocked
              ? 'Permissions are blocked. Open Settings for WakeProof and enable Camera and Notifications.'
              : 'Camera and notification access are both required.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isRequesting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0B1020), Color(0xFF1E293B)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 24),
                        Container(
                          width: 68,
                          height: 68,
                          decoration: const BoxDecoration(
                            color: Color(0xFFF97316),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.alarm, size: 34),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'The alarm that does not trust you.',
                          style: theme.textTheme.displaySmall,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'WakeProof only stops when you prove you are awake with a live camera check.',
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 28),
                        _PermissionCard(
                          title: 'Camera',
                          subtitle:
                              'Needed for face presence and blink verification.',
                          icon: Icons.camera_alt_outlined,
                        ),
                        const SizedBox(height: 14),
                        _PermissionCard(
                          title: 'Notifications',
                          subtitle:
                              'Needed so alarms can break through at wake-up time.',
                          icon: Icons.notifications_active_outlined,
                        ),
                        const SizedBox(height: 14),
                        _PermissionCard(
                          title: 'Exact alarms',
                          subtitle:
                              'Android needs extra reliability permission for precise alarms.',
                          icon: Icons.timer_outlined,
                        ),
                        if (_message != null) ...[
                          const SizedBox(height: 18),
                          Text(
                            _message!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.orange.shade200,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  key: const Key('onboarding_continue_button'),
                  onPressed: _isRequesting ? null : _continue,
                  child: Text(
                    _isRequesting ? 'Preparing WakeProof...' : 'Continue',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(subtitle, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
