import 'package:cloud_firestore/cloud_firestore.dart';

class ServiceRequest {
  final String id, userId, userName, phone, type, description, status;
  final DateTime? preferredDate, createdAt;

  const ServiceRequest({
    required this.id,
    required this.userId,
    required this.userName,
    required this.phone,
    required this.type,
    required this.description,
    required this.status,
    this.preferredDate,
    this.createdAt,
  });

  factory ServiceRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return ServiceRequest(
      id: d.id,
      userId: m['userId'] ?? '',
      userName: m['userName'] ?? '',
      phone: m['phone'] ?? '',
      type: m['type'] ?? '',
      description: m['description'] ?? '',
      status: m['status'] ?? 'open',
      preferredDate: (m['preferredDate'] as Timestamp?)?.toDate(),
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
