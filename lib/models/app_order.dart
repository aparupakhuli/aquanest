import 'package:cloud_firestore/cloud_firestore.dart';

class AppOrder {
  final String id, userId, userName, userEmail, role, status;
  final String paymentMethod, paymentId, address;
  final int total;
  final List<Map<String, dynamic>> items;
  final DateTime? createdAt;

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
  });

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
      items: List<Map<String, dynamic>>.from(m['items'] ?? []),
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
