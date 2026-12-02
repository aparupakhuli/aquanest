import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/referral.dart';

/// Account sheet opened from the avatar on the shop tab.
void showAccountSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => const AccountSheet(),
);

class AccountSheet extends ConsumerWidget {
  const AccountSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(appUserProvider).value;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                InitialAvatar(user?.name ?? '', radius: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.name ?? '', style: text.titleLarge),
                      Text(
                        [user?.email, user?.phone]
                            .whereType<String>()
                            .where((s) => s.isNotEmpty)
                            .join('  •  '),
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const ReferralCard(),
            const SizedBox(height: 20),
            Text('Appearance', style: text.titleMedium),
            const SizedBox(height: 10),
            const ThemeModeSelector(),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              onPressed: () {
                Navigator.pop(context);
                ref.read(authServiceProvider).logout();
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// The user's code to share, what it earns, and any unused rewards.
class ReferralCard extends ConsumerWidget {
  const ReferralCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(appUserProvider).value?.referralCode ?? '';
    final settings =
        ref.watch(referralSettingsProvider).value ?? ReferralSettings.none;
    final coupons = ref.watch(myCouponsProvider).value ?? const <Coupon>[];
    final text = Theme.of(context).textTheme;
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.accentSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.card_giftcard, color: AppColors.accent),
              const SizedBox(width: 10),
              Text('Refer a friend', style: text.titleMedium),
            ],
          ),
          const SizedBox(height: 6),
          Text(_offerText(settings), style: text.bodySmall),
          const SizedBox(height: 14),
          if (code.isEmpty)
            Text(
              'Your code is being created. Check back in a minute.',
              style: text.bodySmall,
            )
          else
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: SelectableText(
                      code,
                      textAlign: TextAlign.center,
                      style: text.titleLarge?.copyWith(letterSpacing: 4),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CircleIconButton(
                  icon: Icons.copy,
                  tooltip: 'Copy code',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) showToast(context, 'Code copied');
                  },
                ),
                const SizedBox(width: 8),
                CircleIconButton(
                  icon: Icons.share_outlined,
                  tooltip: 'Share code',
                  filled: true,
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(text: _shareText(code, settings)),
                  ),
                ),
              ],
            ),
          if (coupons.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Your rewards', style: text.titleSmall),
            const SizedBox(height: 6),
            for (final c in coupons)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Pill(
                  '${formatPercent(c.percent)}% off · '
                  '${c.reason == 'referral' ? 'referral reward' : 'welcome offer'}',
                  color: AppColors.success,
                  icon: Icons.local_offer_outlined,
                ),
              ),
            const SizedBox(height: 4),
            Text('Applied automatically at checkout.', style: text.bodySmall),
          ],
        ],
      ),
    );
  }

  static String _offerText(ReferralSettings s) {
    final friend = s.refereePercent > 0
        ? 'Friends get ${formatPercent(s.refereePercent)}% off their first order'
        : null;
    final you = s.referrerPercent > 0
        ? 'you get ${formatPercent(s.referrerPercent)}% off once it is delivered'
        : null;
    return switch ((friend, you)) {
      (String f, String y) => '$f, and $y.',
      (String f, null) => '$f.',
      (null, String y) => 'Share your code: ${y.replaceFirst('you', 'You')}.',
      _ => 'Share your code with friends who need clean water.',
    };
  }

  static String _shareText(String code, ReferralSettings s) {
    final offer = s.refereePercent > 0
        ? ' and get ${formatPercent(s.refereePercent)}% off your first order'
        : '';
    return 'Join me on AquaNest for water purifiers, filters and service. '
        'Sign up with my code $code$offer.';
  }
}
