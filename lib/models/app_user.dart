import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  final String uid, name, email, phone, role, dealerStatus;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    this.phone = '',
    this.role = 'customer',
    this.dealerStatus = 'none',
  });

  bool get isApprovedDealer => role == 'dealer' && dealerStatus == 'approved';

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return AppUser(
      uid: d.id,
      name: m['name'] ?? '',
      email: m['email'] ?? '',
      phone: m['phone'] ?? '',
      role: m['role'] ?? 'customer',
      dealerStatus: m['dealerStatus'] ?? 'none',
    );
  }
}
