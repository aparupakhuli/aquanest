import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/app_order.dart';
import '../../services/geocoding_service.dart';
import 'package:url_launcher/url_launcher.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('My orders')),
      body: AsyncListView(
        value: ref.watch(myOrdersProvider),
        emptyIcon: Icons.receipt_long_outlined,
        emptyTitle: 'No orders yet',
        emptyMessage: 'Orders you place will show up here',
        itemBuilder: (c, o) =>
            OrderCard(order: o, onReorder: () => _reorder(c, ref, o)),
      ),
    );
  }

  /// Adds the order's items to the cart again, at today's prices.
  void _reorder(BuildContext context, WidgetRef ref, AppOrder order) {
    final products = {
      for (final p in ref.read(productsProvider).value ?? const []) p.id: p,
    };
    final cart = ref.read(cartProvider.notifier);
    var added = 0;
    for (final it in order.items) {
      final p = products[it['productId']];
      final qty = (it['qty'] as num?)?.toInt() ?? 0;
      if (p == null || p.stock <= 0 || qty <= 0) continue;
      cart.add(p, by: qty);
      added++;
    }
    showToast(
      context,
      added == order.items.length
          ? 'Items added to your cart'
          : 'Added $added of ${order.items.length} items (others are unavailable)',
    );
  }
}

/// Expandable order summary, shared by the customer and admin order lists.
class OrderCard extends StatelessWidget {
  final AppOrder order;
  final Widget? trailing;
  final String? extraDetails;
  final VoidCallback? onReorder;
  const OrderCard({
    super.key,
    required this.order,
    this.trailing,
    this.extraDetails,
    this.onReorder,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final itemCount = order.items.fold<int>(
      0,
      (s, it) => s + ((it['qty'] as num?)?.toInt() ?? 0),
    );
    return SectionCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: const RoundedRectangleBorder(),
        leading: CircleAvatar(
          backgroundColor: context.palette.accentSoft,
          child: const Icon(
            Icons.inventory_2_outlined,
            color: AppColors.accent,
          ),
        ),
        title: Text(rupees(order.total), style: text.titleMedium),
        subtitle: Text(
          '$itemCount item${itemCount == 1 ? '' : 's'} · '
          '${formatDate(order.createdAt)}',
          style: text.bodySmall,
        ),
        trailing: trailing ?? StatusChip(order.status),
        children: [
          if (order.priceMismatch)
            const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Pill(
                  'Price check failed: verify before shipping',
                  color: AppColors.danger,
                  icon: Icons.warning_amber_rounded,
                ),
              ),
            ),
          for (final it in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${it['name']}  × ${it['qty']}'
                      '${((it['discountPercent'] as num?) ?? 0) > 0 ? '  (−${formatPercent(it['discountPercent'] as num)}% bulk)' : ''}',
                    ),
                  ),
                  Text(
                    rupees(
                      ((it['unitPrice'] as num?) ?? 0) *
                          ((it['qty'] as num?) ?? 0),
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          if (order.discount > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Referral reward (${formatPercent(order.couponPercent)}% off)',
                      style: const TextStyle(color: AppColors.success),
                    ),
                  ),
                  Text(
                    '−${rupees(order.discount)}',
                    style: const TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(),
          ),
          _detail(context, Icons.payments_outlined, order.paymentLabel, text),
          _detail(context, Icons.location_on_outlined, order.address, text),
          if (extraDetails != null)
            _detail(context, Icons.person_outline, extraDetails!, text),
          if (order.lat != null || onReorder != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 8,
                children: [
                  if (order.lat != null)
                    TextButton.icon(
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: const Text('Open in map'),
                      onPressed: () =>
                          launchUrl(osmLink(order.lat!, order.lng!)),
                    ),
                  if (onReorder != null)
                    TextButton.icon(
                      icon: const Icon(Icons.replay, size: 18),
                      label: const Text('Reorder'),
                      onPressed: onReorder,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _detail(
    BuildContext context,
    IconData icon,
    String value,
    TextTheme text,
  ) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: context.palette.inkMuted),
        const SizedBox(width: 8),
        Expanded(child: Text(value, style: text.bodySmall)),
      ],
    ),
  );
}
