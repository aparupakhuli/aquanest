import 'package:cloud_firestore/cloud_firestore.dart';

/// settings/referral: how much each side of a referral earns.
/// 0 turns that side's reward off. Codes are still tracked either way.
class ReferralSettings {
  /// Discount on the new user's first order, as a percent.
  final double refereePercent;

  /// One-time discount for the referrer once that first order is delivered.
  final double referrerPercent;

  const ReferralSettings({this.refereePercent = 0, this.referrerPercent = 0});

  static const none = ReferralSettings();

  bool get hasRewards => refereePercent > 0 || referrerPercent > 0;

  static double _pct(Object? v) =>
      ((v is num) ? v.toDouble() : 0.0).clamp(0.0, 90.0);

  factory ReferralSettings.fromMap(Map<String, dynamic>? m) => ReferralSettings(
    refereePercent: _pct(m?['refereePercent']),
    referrerPercent: _pct(m?['referrerPercent']),
  );

  factory ReferralSettings.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      ReferralSettings.fromMap(d.data());

  Map<String, dynamic> toMap() => {
    'refereePercent': refereePercent,
    'referrerPercent': referrerPercent,
  };
}

/// users/{uid}/coupons/{id}. Created and marked used only by Cloud Functions.
class Coupon {
  final String id;
  final double percent;
  final String
  reason; // 'welcome' (was referred) | 'referral' (referred someone)
  final DateTime? createdAt;

  const Coupon({
    required this.id,
    required this.percent,
    required this.reason,
    this.createdAt,
  });

  factory Coupon.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return Coupon(
      id: d.id,
      percent: (m['percent'] as num?)?.toDouble() ?? 0,
      reason: m['reason'] as String? ?? 'welcome',
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// Rupee discount for [percent] off [subtotal], rounded like the server does.
int couponDiscount(int subtotal, double percent) =>
    (subtotal * percent / 100).round();

/// The coupon worth the most, or null.
Coupon? bestCoupon(List<Coupon> coupons) => coupons.isEmpty
    ? null
    : coupons.reduce((a, b) => b.percent > a.percent ? b : a);

/// "AB12CD3": upper-case, letters and digits only. Empty if nothing is left.
String normalizeReferralCode(String raw) =>
    raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
