import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/dealer_pricing.dart';
import 'checkout_screen.dart';

/// Header button that opens the cart and shows the item count.
class CartButton extends ConsumerWidget {
  final bool filled;
  const CartButton({super.key, this.filled = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) => CircleIconButton(
    icon: Icons.shopping_bag_outlined,
    tooltip: 'Cart',
    badge: ref.watch(cartCountProvider),
    filled: filled,
    onPressed: () => Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CartScreen())),
  );
}

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(cartLinesProvider);
    final isDealer =
        ref.watch(appUserProvider).value?.isApprovedDealer ?? false;
    final pricing = isDealer
        ? ref.watch(dealerPricingProvider).value ?? DealerPricing.none
        : DealerPricing.none;
    final total = ref.watch(cartTotalProvider);
    final count = ref.watch(cartCountProvider);
    final belowMinimum = ref.watch(cartBelowMinimumProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('My cart')),
      body: lines.isEmpty
          ? EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Your cart is empty',
              message: 'Browse purifiers, filters and spares to get started',
              action: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Text('Start shopping'),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (isDealer &&
                    (pricing.minOrderQty > 1 || pricing.tiers.isNotEmpty))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _DealerTermsBanner(pricing: pricing),
                  ),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _CartRow(
                      line: line,
                      bulk: isDealer,
                      pricing: pricing,
                    ),
                  ),
              ],
            ),
      bottomNavigationBar: lines.isEmpty
          ? null
          : BottomActionBar(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total · $count item${count == 1 ? '' : 's'}',
                          style: text.bodySmall,
                        ),
                        Text(rupees(total), style: text.headlineSmall),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: belowMinimum
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const CheckoutScreen(),
                            ),
                          ),
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.arrow_forward),
                    label: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(belowMinimum ? 'Below minimum' : 'Checkout'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _DealerTermsBanner extends StatelessWidget {
  final DealerPricing pricing;
  const _DealerTermsBanner({required this.pricing});

  @override
  Widget build(BuildContext context) {
    final parts = [
      if (pricing.minOrderQty > 1)
        'Minimum ${pricing.minOrderQty} units per product',
      for (final t in pricing.tiers)
        '${t.minQty}+ units: ${formatPercent(t.discountPercent)}% off',
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.palette.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.storefront_outlined, color: AppColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Dealer terms · ${parts.join(' · ')}',
              style: TextStyle(
                color: context.palette.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartRow extends ConsumerWidget {
  final CartLine line;
  final bool bulk; // approved dealer: show bulk controls and tier hints
  final DealerPricing pricing;
  const _CartRow({
    required this.line,
    required this.bulk,
    required this.pricing,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(cartProvider.notifier);
    final text = Theme.of(context).textTheme;
    final (:item, :price) = line;
    final p = item.product;
    final next = bulk ? pricing.nextTier(item.qty) : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox.square(
          dimension: 84,
          child: ProductImage(
            imageUrl: p.imageUrl,
            category: p.category,
            iconSize: 32,
            radius: BorderRadius.circular(18),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                price.discountPercent > 0
                    ? '${rupees(price.unitPrice)} each '
                          '(${formatPercent(price.discountPercent)}% bulk off ${rupees(price.listUnitPrice)})'
                    : '${rupees(price.unitPrice)} each',
                style: text.bodySmall,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(rupees(price.total), style: text.titleMedium),
                  ),
                  QtyStepper(
                    qty: item.qty,
                    step: bulk ? 10 : 1,
                    // Steps are applied to the live cart state, so quick
                    // repeated taps all count.
                    onStep: (delta) => notifier.add(p, by: delta),
                    onSet: (q) => notifier.setQty(p, q),
                  ),
                ],
              ),
              if (price.belowMinimum)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Pill(
                    'Minimum ${pricing.minOrderQty} units',
                    color: AppColors.danger,
                    icon: Icons.error_outline,
                  ),
                )
              else if (next != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Pill(
                    'Add ${next.minQty - item.qty} more for '
                    '${formatPercent(next.discountPercent)}% off',
                    color: AppColors.accent,
                    icon: Icons.sell_outlined,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// −/+ buttons around a tappable quantity. With [step] > 1 (dealers), long
/// steps are offered too, and tapping the number lets you type any quantity.
/// − qty + control. Dealers also get ±[step] buttons; tapping the number
/// lets the user type an exact quantity.
class QtyStepper extends StatelessWidget {
  final int qty, step;
  final ValueChanged<int> onStep; // relative change
  final ValueChanged<int> onSet; // exact quantity typed by the user
  const QtyStepper({
    super.key,
    required this.qty,
    required this.step,
    required this.onStep,
    required this.onSet,
  });

  Future<void> _typeQty(BuildContext context) async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _QtyDialog(initial: qty),
    );
    if (result != null) onSet(result);
  }

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, int delta, String tip) => IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      iconSize: 18,
      onPressed: () => onStep(delta),
      icon: Icon(icon),
    );
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (step > 1 && qty > step)
            btn(Icons.keyboard_double_arrow_left, -step, 'Decrease by $step'),
          btn(
            qty == 1 ? Icons.delete_outline : Icons.remove,
            -1,
            qty == 1 ? 'Remove' : 'Decrease',
          ),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _typeQty(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              // The number rolls up or down when it changes.
              child: AnimatedSwitcher(
                duration: Motion.of(context, Motion.fast),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(scale: anim, child: child),
                ),
                child: Text(
                  '$qty',
                  key: ValueKey(qty),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
          btn(Icons.add, 1, 'Increase'),
          if (step > 1)
            btn(Icons.keyboard_double_arrow_right, step, 'Increase by $step'),
        ],
      ),
    );
  }
}

/// Owns its controller so it's disposed only after the close animation ends.
class _QtyDialog extends StatefulWidget {
  final int initial;
  const _QtyDialog({required this.initial});
  @override
  State<_QtyDialog> createState() => _QtyDialogState();
}

class _QtyDialogState extends State<_QtyDialog> {
  late final _ctrl = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, int.tryParse(_ctrl.text));

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Quantity'),
    content: TextField(
      controller: _ctrl,
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(5),
      ],
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Set')),
    ],
  );
}
