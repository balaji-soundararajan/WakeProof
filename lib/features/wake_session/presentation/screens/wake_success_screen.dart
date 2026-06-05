import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/app_router.dart';
import '../active_wake_flow.dart';

class WakeSuccessRouteData {
  const WakeSuccessRouteData({required this.label, required this.completedAt});

  final String label;
  final DateTime completedAt;
}

class WakeSuccessScreen extends ConsumerWidget {
  const WakeSuccessScreen({super.key, required this.data});

  final WakeSuccessRouteData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Container(
                width: 84,
                height: 84,
                decoration: const BoxDecoration(
                  color: Color(0xFF22C55E),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, size: 46),
              ),
              const SizedBox(height: 24),
              Text('Wake confirmed', style: theme.textTheme.displaySmall),
              const SizedBox(height: 10),
              Text(
                '${data.label} stopped at ${DateFormat('h:mm a').format(data.completedAt)}',
                style: theme.textTheme.bodyLarge,
              ),
              const Spacer(),
              FilledButton(
                key: const Key('success_return_home_button'),
                onPressed: () {
                  clearActiveWakeFlow(ref);
                  context.go(AppRoutes.home);
                },
                child: const Text('Return Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
