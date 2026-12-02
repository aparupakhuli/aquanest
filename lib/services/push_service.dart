import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// App-wide messenger so push messages can show a snackbar from anywhere.
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Registers this device for FCM and keeps its token on users/{uid}.fcmTokens.
/// The Cloud Functions in functions/ send order, service and dealer updates
/// to those tokens.
///
/// Android only for now: web push needs the Firebase web app + a VAPID key,
/// and iOS needs an APNs key uploaded to Firebase.
class PushService {
  PushService._();
  static final instance = PushService._();

  String? _uid, _token;
  StreamSubscription<String>? _refreshSub;
  StreamSubscription<RemoteMessage>? _messageSub;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  CollectionReference<Map<String, dynamic>> get _users =>
      FirebaseFirestore.instance.collection('users');

  Future<void> register(String uid) async {
    if (!_supported || _uid == uid) return;
    _uid = uid;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      _token = await messaging.getToken();
      if (_token != null) await _save(uid, _token!);

      _refreshSub ??= messaging.onTokenRefresh.listen((t) async {
        final current = _uid;
        if (current == null) return;
        if (_token != null) await _remove(current, _token!);
        _token = t;
        await _save(current, t);
      });

      // Background/terminated messages are shown by the OS; show foreground
      // ones in-app.
      _messageSub ??= FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n == null) return;
        scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text([n.title, n.body].whereType<String>().join('\n')),
          ),
        );
      });
    } catch (e) {
      debugPrint('Push registration failed: $e');
    }
  }

  /// Call before signing out so the next user on this device doesn't
  /// receive the previous user's notifications.
  Future<void> unregister() async {
    final uid = _uid, token = _token;
    _uid = null;
    if (!_supported || uid == null || token == null) return;
    try {
      await _remove(uid, token);
      await FirebaseMessaging.instance.deleteToken();
      _token = null;
    } catch (e) {
      debugPrint('Push unregister failed: $e');
    }
  }

  Future<void> _save(String uid, String token) => _users.doc(uid).update({
    'fcmTokens': FieldValue.arrayUnion([token]),
  });

  Future<void> _remove(String uid, String token) => _users.doc(uid).update({
    'fcmTokens': FieldValue.arrayRemove([token]),
  });
}
