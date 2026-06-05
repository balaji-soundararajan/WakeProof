import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/app_router.dart';

class RingingScreen extends StatelessWidget {
  const RingingScreen({super.key, required this.data});

  final RingingRouteData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              colors: [Color(0xFFF97316), Color(0xFF0B1020)],
              radius: 1.25,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 24),
                  Text(
                    DateFormat('h:mm a').format(data.trigger.triggeredAt.toLocal()),
                    style: theme.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    data.trigger.label,
                    style: theme.textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const Spacer(),
                  Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white24, width: 2),
                    ),
                    child: const Icon(Icons.alarm_on, size: 88),
                  ),
                  const Spacer(),
                  Text(
                    'Prove you are awake to stop the alarm.',
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    key: const Key('ringing_awake_button'),
                    onPressed: () {
                      context.go(
                        AppRoutes.verification,
                        extra: VerificationRouteData(
                          trigger: data.trigger,
                          wakeSessionId: data.wakeSessionId,
                        ),
                      );
                    },
                    child: const Text("I'm Awake"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
