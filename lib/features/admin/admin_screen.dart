import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/seed_service.dart';
import '../../models/dealer_pricing.dart';
import '../../models/referral.dart';
import '../customer/orders_screen.dart';
import 'dealer_pricing_dialog.dart';
import 'referral_settings_dialog.dart';

const _orderStatuses = [
  'placed',
  'confirmed',
  'shipped',
  'delivered',
  'cancelled',
];
const _serviceStatuses = ['open', 'scheduled', 'completed', 'cancelled'];

class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  Future<void> _seed(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Add default products?'),
        content: const Text(
          'Adds any catalogue products that are missing. Existing products '
          'are not changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Add products'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final n = await SeedService().seed();
      if (context.mounted) {
        showToast(
          context,
          n == 0 ? 'Catalogue already complete' : 'Added $n products',
        );
      }
    } catch (e) {
      if (context.mounted) {
        showToast(context, 'Seeding failed: ${errorMessage(e)}');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keep dealer pricing loaded so the editor opens with the saved values.
    ref.watch(dealerPricingProvider);
    ref.watch(referralSettingsProvider);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('AquaNest Admin'),
          actions: [
            PopupMenuButton<String>(
              onSelected: (v) => switch (v) {
                'seed' => _seed(context),
                'pricing' => showDealerPricingDialog(
                  context,
                  ref.read(dealerPricingProvider).value ?? DealerPricing.none,
                ),
                'referral' => showReferralSettingsDialog(
                  context,
                  ref.read(referralSettingsProvider).value ??
                      ReferralSettings.none,
                ),
                'appearance' => showDialog<void>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: const Text('Appearance'),
                    content: const ThemeModeSelector(),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
                _ => ref.read(authServiceProvider).logout(),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'pricing',
                  child: ListTile(
                    leading: Icon(Icons.sell_outlined),
                    title: Text('Dealer pricing'),
                  ),
                ),
                PopupMenuItem(
                  value: 'referral',
                  child: ListTile(
                    leading: Icon(Icons.card_giftcard_outlined),
                    title: Text('Referral rewards'),
                  ),
                ),
                PopupMenuItem(
                  value: 'seed',
                  child: ListTile(
                    leading: Icon(Icons.inventory_2_outlined),
                    title: Text('Add default products'),
                  ),
                ),
                PopupMenuItem(
                  value: 'appearance',
                  child: ListTile(
                    leading: Icon(Icons.dark_mode_outlined),
                    title: Text('Appearance'),
                  ),
                ),
                PopupMenuItem(
                  value: 'logout',
                  child: ListTile(
                    leading: Icon(Icons.logout),
                    title: Text('Sign out'),
                  ),
                ),
              ],
            ),
          ],
          bottom: TabBar(
            indicatorColor: context.palette.ink,
            labelColor: context.palette.ink,
            unselectedLabelColor: context.palette.inkMuted,
            tabs: [
              Tab(text: 'Orders'),
              Tab(text: 'Dealers'),
              Tab(text: 'Service desk'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_OrdersTab(), _DealersTab(), _ServiceTab()],
        ),
      ),
    );
  }
}

Future<void> _update(
  BuildContext context,
  String collection,
  String id,
  Map<String, Object?> data,
) async {
  try {
    await FirebaseFirestore.instance
        .collection(collection)
        .doc(id)
        .update(data);
  } catch (e) {
    if (context.mounted) {
      showToast(context, 'Update failed: ${errorMessage(e)}');
    }
  }
}

class _StatusDropdown extends StatelessWidget {
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  const _StatusDropdown({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => DropdownButton<String>(
    // Show unknown statuses as-is rather than masking them as the default.
    value: value,
    underline: const SizedBox(),
    borderRadius: BorderRadius.circular(16),
    items: [
      for (final s in {...options, value})
        DropdownMenuItem(value: s, child: StatusChip(s)),
    ],
    onChanged: (v) {
      if (v != null && v != value) onChanged(v);
    },
  );
}

class _OrdersTab extends ConsumerWidget {
  const _OrdersTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncListView(
    value: ref.watch(allOrdersProvider),
    maxWidth: 900,
    emptyIcon: Icons.receipt_long_outlined,
    emptyTitle: 'No orders yet',
    itemBuilder: (c, o) => OrderCard(
      order: o,
      extraDetails:
          '${o.userName.isEmpty ? o.userEmail : '${o.userName} · ${o.userEmail}'}'
          '${o.role == 'dealer' ? ' (Dealer)' : ''}',
      trailing: _StatusDropdown(
        value: o.status,
        options: _orderStatuses,
        onChanged: (v) => _update(c, 'orders', o.id, {'status': v}),
      ),
    ),
  );
}

class _DealersTab extends ConsumerWidget {
  const _DealersTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncListView(
    value: ref.watch(dealersProvider),
    maxWidth: 900,
    emptyIcon: Icons.storefront_outlined,
    emptyTitle: 'No dealer registrations',
    itemBuilder: (c, d) {
      void set(String s) => _update(c, 'users', d.uid, {'dealerStatus': s});
      return SectionCard(
        child: Row(
          children: [
            InitialAvatar(d.name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${d.email}\n${d.phone}',
                    style: Theme.of(c).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  StatusChip(d.dealerStatus),
                ],
              ),
            ),
            if (d.dealerStatus != 'approved')
              IconButton.filledTonal(
                tooltip: 'Approve',
                color: AppColors.success,
                onPressed: () => set('approved'),
                icon: const Icon(Icons.check),
              ),
            if (d.dealerStatus != 'rejected')
              IconButton.filledTonal(
                tooltip: 'Reject',
                color: AppColors.danger,
                onPressed: () => set('rejected'),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      );
    },
  );
}

class _ServiceTab extends ConsumerWidget {
  const _ServiceTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncListView(
    value: ref.watch(allServiceProvider),
    maxWidth: 900,
    emptyIcon: Icons.build_outlined,
    emptyTitle: 'No service requests',
    itemBuilder: (c, r) => SectionCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r.type} · ${r.userName}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(r.description),
                const SizedBox(height: 6),
                Text(
                  'Phone ${r.phone} · Preferred ${formatDate(r.preferredDate)}',
                  style: Theme.of(c).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          _StatusDropdown(
            value: r.status,
            options: _serviceStatuses,
            onChanged: (v) =>
                _update(c, 'serviceRequests', r.id, {'status': v}),
          ),
        ],
      ),
    ),
  );
}
