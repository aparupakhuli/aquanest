import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_user.dart';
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
  Map<String, CartItem> build() => {};

  void add(Product p) {
    final cur = state[p.id];
    state = {...state, p.id: CartItem(p, (cur?.qty ?? 0) + 1)};
  }

  void decrement(String id) {
    final cur = state[id];
    if (cur == null) return;
    final next = {...state};
    cur.qty <= 1
        ? next.remove(id)
        : next[id] = CartItem(cur.product, cur.qty - 1);
    state = next;
  }

  void clear() => state = {};
}

final cartProvider = NotifierProvider<CartNotifier, Map<String, CartItem>>(
  CartNotifier.new,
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
