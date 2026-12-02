import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_user.dart';
import '../models/dealer_pricing.dart';
import '../models/referral.dart';
import '../services/auth_service.dart';
import '../models/product.dart';
import "../services/order_service.dart";
import '../models/app_order.dart';
import '../models/service_request.dart';

final authServiceProvider = Provider((_) => AuthService());
final orderServiceProvider = Provider((_) => OrderService());

final authStateProvider = StreamProvider<User?>(
  (_) => FirebaseAuth.instance.authStateChanges(),
);

final appUserProvider = StreamProvider<AppUser?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromDoc(s) : null);
});
final productsProvider = StreamProvider<List<Product>>((ref) {
  return FirebaseFirestore.instance
      .collection('products')
      .orderBy('category')
      .snapshots()
      .map((s) => s.docs.map(Product.fromDoc).toList());
});

class CartItem {
  final Product product;
  final int qty;
  const CartItem(this.product, this.qty);
}

class CartNotifier extends Notifier<Map<String, CartItem>> {
  @override
  Map<String, CartItem> build() {
    // A new sign-in starts with an empty cart, so carts never leak between
    // accounts on a shared device.
    ref.watch(authStateProvider.select((a) => a.value?.uid));
    return {};
  }

  void add(Product p, {int by = 1}) => setQty(p, (state[p.id]?.qty ?? 0) + by);

  /// Adds one more, or starts the line at [startQty] (the dealer minimum).
  void addOrStart(Product p, int startQty) =>
      add(p, by: state.containsKey(p.id) ? 1 : startQty);

  void decrement(String id, {int by = 1}) {
    final cur = state[id];
    if (cur != null) setQty(cur.product, cur.qty - by);
  }

  /// Sets an exact quantity; 0 or less removes the line.
  void setQty(Product p, int qty) {
    final next = {...state};
    qty <= 0 ? next.remove(p.id) : next[p.id] = CartItem(p, qty);
    state = next;
  }

  void clear() => state = {};
}

final cartProvider = NotifierProvider<CartNotifier, Map<String, CartItem>>(
  CartNotifier.new,
);

final cartCountProvider = Provider<int>(
  (ref) => ref.watch(cartProvider).values.fold(0, (s, i) => s + i.qty),
);

/// Admin-managed dealer bulk rules (minimum quantity, tier discounts).
final dealerPricingProvider = StreamProvider<DealerPricing>((ref) {
  return FirebaseFirestore.instance
      .doc('settings/dealerPricing')
      .snapshots()
      .map(DealerPricing.fromDoc);
});

final referralSettingsProvider = StreamProvider<ReferralSettings>((ref) {
  return FirebaseFirestore.instance
      .doc('settings/referral')
      .snapshots()
      .map(ReferralSettings.fromDoc);
});

/// The signed-in user's unused coupons, best first.
final myCouponsProvider = StreamProvider<List<Coupon>>((ref) {
  final uid = ref.watch(authStateProvider.select((a) => a.value?.uid));
  if (uid == null) return Stream.value(const []);
  return FirebaseFirestore.instance
      .collection('users/$uid/coupons')
      .where('status', isEqualTo: 'available')
      .snapshots()
      .map(
        (s) =>
            s.docs.map(Coupon.fromDoc).toList()
              ..sort((a, b) => b.percent.compareTo(a.percent)),
      );
});

/// Units a new cart line starts with: the dealer minimum, otherwise 1.
final startQtyProvider = Provider<int>((ref) {
  final dealer = ref.watch(appUserProvider).value?.isApprovedDealer ?? false;
  if (!dealer) return 1;
  return ref.watch(dealerPricingProvider).value?.minOrderQty ?? 1;
});

typedef CartLine = ({CartItem item, LinePrice price});

/// Every cart line priced for the signed-in user. Cart, checkout and the
/// saved order all read prices from here.
final cartLinesProvider = Provider<List<CartLine>>((ref) {
  final user = ref.watch(appUserProvider).value;
  final pricing = user?.isApprovedDealer ?? false
      ? ref.watch(dealerPricingProvider).value ?? DealerPricing.none
      : DealerPricing.none;
  return [
    for (final item in ref.watch(cartProvider).values)
      (item: item, price: LinePrice.of(item.product, user, item.qty, pricing)),
  ];
});

final cartTotalProvider = Provider<int>(
  (ref) => ref.watch(cartLinesProvider).fold(0, (s, l) => s + l.price.total),
);

/// True when a dealer line is under the minimum order quantity.
final cartBelowMinimumProvider = Provider<bool>(
  (ref) => ref.watch(cartLinesProvider).any((l) => l.price.belowMinimum),
);

final myOrdersProvider = StreamProvider<List<AppOrder>>((ref) {
  final u = ref.watch(authStateProvider).value;
  if (u == null) return Stream.value([]);
  // No orderBy here, so no composite index is needed; we sort on the client
  return FirebaseFirestore.instance
      .collection('orders')
      .where('userId', isEqualTo: u.uid)
      .snapshots()
      .map((s) {
        final list = s.docs.map(AppOrder.fromDoc).toList();
        list.sort(
          (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
            a.createdAt ?? DateTime.now(),
          ),
        );
        return list;
      });
});

// ---------- Admin ----------
final allOrdersProvider = StreamProvider<List<AppOrder>>((ref) {
  return FirebaseFirestore.instance.collection('orders').snapshots().map((s) {
    final l = s.docs.map(AppOrder.fromDoc).toList();
    l.sort(
      (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
        a.createdAt ?? DateTime.now(),
      ),
    );
    return l;
  });
});

final dealersProvider = StreamProvider<List<AppUser>>((ref) {
  return FirebaseFirestore.instance
      .collection('users')
      .where('role', isEqualTo: 'dealer')
      .snapshots()
      .map((s) => s.docs.map(AppUser.fromDoc).toList());
});

final allServiceProvider = StreamProvider<List<ServiceRequest>>((ref) {
  return FirebaseFirestore.instance
      .collection('serviceRequests')
      .snapshots()
      .map((s) {
        final l = s.docs.map(ServiceRequest.fromDoc).toList();
        l.sort(
          (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
            a.createdAt ?? DateTime.now(),
          ),
        );
        return l;
      });
});

// ---------- Customer ----------
final myServiceProvider = StreamProvider<List<ServiceRequest>>((ref) {
  final u = ref.watch(authStateProvider).value;
  if (u == null) return Stream.value([]);
  return FirebaseFirestore.instance
      .collection('serviceRequests')
      .where('userId', isEqualTo: u.uid)
      .snapshots()
      .map((s) => s.docs.map(ServiceRequest.fromDoc).toList());
});
