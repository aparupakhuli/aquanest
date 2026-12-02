import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../core/providers.dart';

const kRazorpayKeyId = 'rzp_test_XXXXXXXXXXXXXX'; // paste your TEST Key ID

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});
  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _address = TextEditingController();
  late final Razorpay _rz;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _rz = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onError);
  }

  @override
  void dispose() {
    _rz.clear();
    _address.dispose();
    super.dispose();
  }

  int get _total {
    final user = ref.read(appUserProvider).value;
    return ref
        .read(cartProvider)
        .values
        .fold<int>(0, (s, c) => s + c.product.priceFor(user) * c.qty);
  }

  bool _validAddress() {
    if (_address.text.trim().length < 10) {
      _toast('Please enter your full delivery address');
      return false;
    }
    return true;
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _payOnline() {
    if (!_validAddress()) return;
    final user = ref.read(appUserProvider).value!;
    setState(() => _busy = true);
    _rz.open({
      'key': kRazorpayKeyId,
      'amount': _total * 100, // paise
      'name': 'AquaStore',
      'description': 'Order payment',
      'prefill': {'contact': user.phone, 'email': user.email},
      'theme': {'color': '#1565C0'},
    });
  }

  Future<void> _onSuccess(PaymentSuccessResponse r) async {
    await _saveOrder('razorpay', r.paymentId ?? '');
  }

  void _onError(PaymentFailureResponse r) {
    if (!mounted) return;
    setState(() => _busy = false);
    _toast('Payment failed: ${r.message ?? 'cancelled'}');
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
            cart: ref.read(cartProvider),
            address: _address.text.trim(),
            paymentMethod: method,
            paymentId: paymentId,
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
        _toast('Could not save order: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final user = ref.watch(appUserProvider).value;
    final total = cart.values.fold<int>(
      0,
      (s, c) => s + c.product.priceFor(user) * c.qty,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Order summary', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final c in cart.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text('${c.product.name} × ${c.qty}')),
                  Text('₹${c.product.priceFor(user) * c.qty}'),
                ],
              ),
            ),
          const Divider(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                '₹$total',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _address,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Delivery address',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _payOnline,
            icon: const Icon(Icons.payment),
            label: Text('Pay ₹$total online'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _payCod,
            child: const Text('Cash on delivery'),
          ),
        ],
      ),
    );
  }
}
