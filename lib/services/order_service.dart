import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/providers.dart';
import '../models/app_user.dart';

class OrderService {
  Future<String> placeOrder({
    required AppUser user,
    required Map<String, CartItem> cart,
    required String address,
    required String paymentMethod, // 'razorpay' | 'cod'
    String paymentId = '',
  }) async {
    // Snapshot prices into the order so later price changes don't alter it
    final items = cart.values
        .map(
          (c) => {
            'productId': c.product.id,
            'name': c.product.name,
            'qty': c.qty,
            'unitPrice': c.product.priceFor(user),
          },
        )
        .toList();
    final total = cart.values.fold<int>(
      0,
      (s, c) => s + c.product.priceFor(user) * c.qty,
    );

    final ref = await FirebaseFirestore.instance.collection('orders').add({
      'userId': user.uid,
      'userName': user.name,
      'userEmail': user.email,
      'role': user.role,
      'items': items,
      'total': total,
      'status': 'placed',
      'paymentMethod': paymentMethod,
      'paymentId': paymentId,
      'address': address,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }
}
