import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/referral.dart';
import 'map_picker_screen.dart';

const kRazorpayKeyId = 'rzp_test_U7CEXjSV7PZcj7'; // TEST Key ID (public, safe)

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});
  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _address = TextEditingController();
  Razorpay? _rz; // null on web, where the plugin doesn't exist
  bool _busy = false;
  bool _cod = false;
  bool _useCoupon = true;
  PickedLocation? _location; // set when the address was picked on the map

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _rz = Razorpay()
        ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess)
        ..on(Razorpay.EVENT_PAYMENT_ERROR, _onError)
        ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    }
  }

  @override
  void dispose() {
    _rz?.clear();
    _address.dispose();
    super.dispose();
  }

  /// The best unused coupon, unless the user switched it off.
  Coupon? _coupon(List<Coupon> coupons) =>
      _useCoupon ? bestCoupon(coupons) : null;

  /// What the customer pays: cart total minus the coupon discount.
  int get _total {
    final subtotal = ref.read(cartTotalProvider);
    final coupon = _coupon(ref.read(myCouponsProvider).value ?? const []);
    return subtotal -
        (coupon == null ? 0 : couponDiscount(subtotal, coupon.percent));
  }

  bool _validAddress() {
    if (ref.read(cartBelowMinimumProvider)) {
      showToast(context, 'Some items are below the dealer minimum quantity');
      return false;
    }
    if (_address.text.trim().length < 10) {
      showToast(context, 'Please enter your full delivery address');
      return false;
    }
    return true;
  }

  Future<void> _payOnline() async {
    if (!_validAddress()) return;
    // Web (no plugin): use the simulated test payment
    if (_rz == null) {
      await _simulatedPayment();
      return;
    }
    final user = ref.read(appUserProvider).value!;
    setState(() => _busy = true);
    _rz!.open({
      'key': kRazorpayKeyId,
      'amount': _total * 100, // paise
      'name': 'AquaNest',
      'description': 'Order payment',
      'prefill': {'contact': user.phone, 'email': user.email},
      'theme': {'color': '#1565C0'},
    });
  }

  Future<void> _simulatedPayment() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Test payment (simulated)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TextField(
              decoration: InputDecoration(
                labelText: 'Card number',
                hintText: '4111 1111 1111 1111',
              ),
            ),
            const Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(labelText: 'MM/YY'),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    obscureText: true,
                    decoration: InputDecoration(labelText: 'CVV'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Test mode: no real money is charged.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Pay ${rupees(_total)}'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;
    setState(() => _busy = true);
    await Future.delayed(const Duration(milliseconds: 1200));
    await _saveOrder(
      'razorpay_test_simulated',
      'sim_${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  Future<void> _onSuccess(PaymentSuccessResponse r) async {
    await _saveOrder('razorpay', r.paymentId ?? '');
  }

  void _onError(PaymentFailureResponse r) {
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, 'Payment failed: ${r.message ?? 'cancelled'}');
  }

  // Wallets like Paytm hand off to their own app and report back through the
  // success/error events, so only release the buttons here.
  void _onExternalWallet(ExternalWalletResponse r) {
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(
      context,
      'Complete the payment in ${r.walletName ?? 'your wallet'}',
    );
  }

  Future<void> _pickOnMap() async {
    final picked = await Navigator.of(context).push<PickedLocation>(
      MaterialPageRoute(builder: (_) => MapPickerScreen(initial: _location)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _location = picked;
      if (picked.address.isNotEmpty) _address.text = picked.address;
    });
  }

  Future<void> _payCod() async {
    if (!_validAddress()) return;
    setState(() => _busy = true);
    await _saveOrder('cod', '');
  }

  Future<void> _saveOrder(String method, String paymentId) async {
    try {
      final user = ref.read(appUserProvider).value!;
      await ref
          .read(orderServiceProvider)
          .placeOrder(
            user: user,
            lines: ref.read(cartLinesProvider),
            address: _address.text.trim(),
            location: _location == null
                ? null
                : (lat: _location!.lat, lng: _location!.lng),
            paymentMethod: method,
            paymentId: paymentId,
            coupon: _coupon(ref.read(myCouponsProvider).value ?? const []),
          );
      ref.read(cartProvider.notifier).clear();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).popUntil((r) => r.isFirst);
      messenger.showSnackBar(
        const SnackBar(content: Text('Order placed successfully!')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showToast(context, 'Could not save order: ${errorMessage(e)}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(cartLinesProvider);
    final subtotal = ref.watch(cartTotalProvider);
    final coupons = ref.watch(myCouponsProvider).value ?? const <Coupon>[];
    final best = bestCoupon(coupons);
    final coupon = _coupon(coupons);
    final discount = coupon == null
        ? 0
        : couponDiscount(subtotal, coupon.percent);
    final total = subtotal - discount;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Order summary', style: text.titleMedium),
          const SizedBox(height: 10),
          SectionCard(
            child: Column(
              children: [
                for (final (:item, :price) in lines)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text('× ${item.qty}', style: text.bodySmall),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 86,
                          child: Text(
                            rupees(price.total),
                            textAlign: TextAlign.end,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(),
                ),
                if (discount > 0) ...[
                  Row(
                    children: [
                      Expanded(child: Text('Subtotal', style: text.bodySmall)),
                      Text(rupees(subtotal), style: text.bodySmall),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Reward (${formatPercent(coupon!.percent)}% off)',
                          style: const TextStyle(color: AppColors.success),
                        ),
                      ),
                      Text(
                        '−${rupees(discount)}',
                        style: const TextStyle(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(child: Text('Total', style: text.titleMedium)),
                    Text(rupees(total), style: text.titleLarge),
                  ],
                ),
              ],
            ),
          ),
          if (best != null) ...[
            const SizedBox(height: 12),
            _CouponCard(
              coupon: best,
              applied: coupon != null,
              onChanged: _busy ? null : (v) => setState(() => _useCoupon = v),
            ),
          ],
          const SizedBox(height: 24),
          Text('Delivery address', style: text.titleMedium),
          const SizedBox(height: 10),
          TextField(
            controller: _address,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'House no., street, area, city, PIN code',
              prefixIcon: Padding(
                padding: EdgeInsets.only(bottom: 40),
                child: Icon(Icons.location_on_outlined),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickOnMap,
            icon: Icon(_location == null ? Icons.map_outlined : Icons.check),
            label: Text(
              _location == null ? 'Pick on map' : 'Location pinned · change',
            ),
          ),
          const SizedBox(height: 24),
          Text('Payment method', style: text.titleMedium),
          const SizedBox(height: 10),
          _PaymentOption(
            icon: Icons.credit_card,
            title: 'Pay online',
            subtitle: 'UPI, cards and netbanking via Razorpay',
            selected: !_cod,
            onTap: () => setState(() => _cod = false),
          ),
          const SizedBox(height: 10),
          _PaymentOption(
            icon: Icons.payments_outlined,
            title: 'Cash on delivery',
            subtitle: 'Pay when your order arrives',
            selected: _cod,
            onTap: () => setState(() => _cod = true),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: BusyButton(
          busy: _busy,
          onPressed: _cod ? _payCod : _payOnline,
          label: _cod
              ? 'Place order · ${rupees(total)}'
              : 'Pay ${rupees(total)}',
        ),
      ),
    );
  }
}

class _CouponCard extends StatelessWidget {
  final Coupon coupon;
  final bool applied;
  final ValueChanged<bool>? onChanged;
  const _CouponCard({
    required this.coupon,
    required this.applied,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: context.palette.accentSoft,
      borderRadius: BorderRadius.circular(20),
    ),
    child: SwitchListTile(
      value: applied,
      onChanged: onChanged,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      secondary: const Icon(Icons.card_giftcard, color: AppColors.accent),
      title: Text(
        '${formatPercent(coupon.percent)}% off this order',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        coupon.reason == 'referral'
            ? 'Reward for referring a friend'
            : 'Welcome offer from your referral',
      ),
    ),
  );
}

class _PaymentOption extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _PaymentOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? context.palette.accentSoft : context.palette.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.accent : context.palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? AppColors.accent : context.palette.inkMuted,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppColors.accent : context.palette.border,
            ),
          ],
        ),
      ),
    );
  }
}
