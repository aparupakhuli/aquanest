import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/widgets.dart';
import '../../models/dealer_pricing.dart';

/// Admin editor for settings/dealerPricing: minimum order quantity and
/// quantity discount tiers for approved dealers.
Future<void> showDealerPricingDialog(
  BuildContext context,
  DealerPricing current,
) => showDialog<void>(
  context: context,
  builder: (_) => _DealerPricingDialog(current),
);

class _DealerPricingDialog extends StatefulWidget {
  final DealerPricing current;
  const _DealerPricingDialog(this.current);
  @override
  State<_DealerPricingDialog> createState() => _DealerPricingDialogState();
}

class _DealerPricingDialogState extends State<_DealerPricingDialog> {
  late final _moq = TextEditingController(
    text: '${widget.current.minOrderQty}',
  );
  late final List<(TextEditingController, TextEditingController)> _tiers = [
    for (final t in widget.current.tiers)
      _row('${t.minQty}', '${t.discountPercent}'),
  ];
  bool _saving = false;

  (TextEditingController, TextEditingController) _row([
    String qty = '',
    String pct = '',
  ]) => (TextEditingController(text: qty), TextEditingController(text: pct));

  @override
  void dispose() {
    _moq.dispose();
    for (final (a, b) in _tiers) {
      a.dispose();
      b.dispose();
    }
    super.dispose();
  }

  DealerPricing? _parse() {
    final moq = int.tryParse(_moq.text) ?? 0;
    if (moq < 1) return null;
    final tiers = <PriceTier>[];
    for (final (q, p) in _tiers) {
      if (q.text.isEmpty && p.text.isEmpty) continue;
      final qty = int.tryParse(q.text) ?? 0;
      final pct = double.tryParse(p.text) ?? -1;
      if (qty < 1 || pct <= 0 || pct >= 100) return null;
      tiers.add(PriceTier(qty, pct));
    }
    tiers.sort((a, b) => a.minQty.compareTo(b.minQty));
    return DealerPricing(minOrderQty: moq, tiers: tiers);
  }

  Future<void> _save() async {
    final pricing = _parse();
    if (pricing == null) {
      return showToast(
        context,
        'Minimum must be 1 or more; each tier needs a quantity and a discount between 0 and 100%',
      );
    }
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance
          .doc('settings/dealerPricing')
          .set(pricing.toMap());
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showToast(context, 'Could not save: ${errorMessage(e)}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return AlertDialog(
      title: const Text('Dealer pricing'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Applies to approved dealers only, on top of wholesale prices. '
                'Customers always pay retail.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _moq,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: const InputDecoration(
                  labelText: 'Minimum units per product',
                  helperText: '1 = no minimum',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Quantity discounts',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final (i, (qty, pct)) in _tiers.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qty,
                          keyboardType: TextInputType.number,
                          inputFormatters: digits,
                          decoration: const InputDecoration(
                            labelText: 'From units',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: pct,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(labelText: '% off'),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove tier',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => setState(() {
                          final (a, b) = _tiers.removeAt(i);
                          a.dispose();
                          b.dispose();
                        }),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Add tier'),
                  onPressed: () => setState(() => _tiers.add(_row())),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
