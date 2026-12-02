import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'push_service.dart';

class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  Future<void> login(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email, password: password);

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required bool asDealer,
    String referralCode = '',
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _db.collection('users').doc(cred.user!.uid).set({
      'name': name,
      'email': email,
      'phone': phone,
      'role': asDealer ? 'dealer' : 'customer',
      'dealerStatus': asDealer ? 'pending' : 'none',
      // Resolved and rewarded by the onUserCreated Cloud Function.
      if (referralCode.isNotEmpty) 'referredByCode': referralCode,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> logout() async {
    await PushService.instance.unregister();
    await _auth.signOut();
  }
}
