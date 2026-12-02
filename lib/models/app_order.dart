import 'package:cloud_firestore/cloud_firestore.dart';

class AppOrder {
  final String id, userId, userName, userEmail, role, status;
  final String paymentMethod, paymentId, address, userPhone;
  final int total;
  final int discount; // referral reward taken off the subtotal
  final double couponPercent;
  final List<Map<String, dynamic>> items;
  final DateTime? createdAt;
  final double? lat, lng; // delivery point picked on the map
  final bool priceMismatch; // set by the verifyOrder Cloud Function

  const AppOrder({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.role,
    required this.status,
    required this.paymentMethod,
    required this.paymentId,
    required this.address,
    required this.total,
    required this.items,
    this.createdAt,
    this.userPhone = '',
    this.lat,
    this.lng,
    this.priceMismatch = false,
    this.discount = 0,
    this.couponPercent = 0,
  });

  String get paymentLabel => switch (paymentMethod) {
    'cod' => 'Cash on delivery',
    'razorpay' => 'Paid online',
    'razorpay_test_simulated' => 'Paid online (test)',
    final m => m,
  };

  factory AppOrder.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return AppOrder(
      id: d.id,
      userId: m['userId'] ?? '',
      userName: m['userName'] ?? '',
      userEmail: m['userEmail'] ?? '',
      role: m['role'] ?? 'customer',
      status: m['status'] ?? 'placed',
      paymentMethod: m['paymentMethod'] ?? '',
      paymentId: m['paymentId'] ?? '',
      address: m['address'] ?? '',
      total: (m['total'] ?? 0).toInt(),
      discount: (m['discount'] as num?)?.toInt() ?? 0,
      couponPercent: (m['couponPercent'] as num?)?.toDouble() ?? 0,
      items: List<Map<String, dynamic>>.from(m['items'] ?? []),
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
      userPhone: m['userPhone'] ?? '',
      lat: (m['location'] as GeoPoint?)?.latitude,
      lng: (m['location'] as GeoPoint?)?.longitude,
      priceMismatch: m['priceCheck'] == 'mismatch',
    );
  }
}
