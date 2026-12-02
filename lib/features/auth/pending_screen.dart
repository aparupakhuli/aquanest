import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Shown to dealers whose application is pending or was rejected.
class PendingScreen extends ConsumerWidget {
  const PendingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rejected =
        ref.watch(appUserProvider).value?.dealerStatus == 'rejected';
    return Scaffold(
      body: SafeArea(
        child: EmptyState(
          icon: rejected ? Icons.block : Icons.hourglass_top_rounded,
          color: rejected ? AppColors.danger : AppColors.warning,
          title: rejected ? 'Dealer application rejected' : 'Approval pending',
          message: rejected
              ? 'Your dealer application was not approved. '
                    'Please contact AquaNest support for details.'
              : 'Thanks for registering as a dealer. An admin will review '
                    'your account. This page updates automatically once you '
                    'are approved.',
          action: OutlinedButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
            onPressed: () => ref.read(authServiceProvider).logout(),
          ),
        ),
      ),
    );
  }
}
