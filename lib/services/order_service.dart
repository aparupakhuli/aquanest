import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/providers.dart';
import '../models/app_user.dart';

class OrderService {
  Future<String> placeOrder({
    required AppUser user,
    required List<CartLine> lines,
    required String address,
    required String
    paymentMethod, // 'razorpay' | 'cod' | 'razorpay_test_simulated'
    String paymentId = '',
    ({double lat, double lng})? location,
  }) async {
    // Prices are copied into the order so later price changes don't alter it.
    final items = [
      for (final l in lines)
        {
          'productId': l.item.product.id,
          'name': l.item.product.name,
          'qty': l.price.qty,
          'listUnitPrice': l.price.listUnitPrice,
          'discountPercent': l.price.discountPercent,
          'unitPrice': l.price.unitPrice,
        },
    ];
    final total = lines.fold<int>(0, (s, l) => s + l.price.total);

    final ref = await FirebaseFirestore.instance.collection('orders').add({
      'userId': user.uid,
      'userName': user.name,
      'userEmail': user.email,
      'userPhone': user.phone,
      'role': user.role,
      'items': items,
      'total': total,
      'status': 'placed',
      'paymentMethod': paymentMethod,
      'paymentId': paymentId,
      'address': address,
      if (location != null) 'location': GeoPoint(location.lat, location.lng),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }
}
