import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_user.dart';
import 'product.dart';

/// Quantity discount: [discountPercent] off when a line has at least [minQty] units.
class PriceTier {
  final int minQty;
  final double discountPercent;
  const PriceTier(this.minQty, this.discountPercent);

  Map<String, Object> toMap() => {
    'minQty': minQty,
    'discountPercent': discountPercent,
  };
}

/// Dealer bulk-order rules, stored in settings/dealerPricing and edited by admin.
/// Only approved dealers are affected; customers always pay retail.
class DealerPricing {
  final int minOrderQty;
  final List<PriceTier> tiers; // sorted by minQty ascending

  const DealerPricing({this.minOrderQty = 1, this.tiers = const []});

  static const none = DealerPricing();

  factory DealerPricing.fromMap(Map<String, dynamic>? m) {
    if (m == null) return none;
    final tiers =
        [
            for (final t in (m['tiers'] as List?) ?? const [])
              if (t is Map)
                PriceTier(
                  (t['minQty'] as num?)?.toInt() ?? 0,
                  (t['discountPercent'] as num?)?.toDouble() ?? 0,
                ),
          ]
          ..removeWhere((t) => t.minQty < 1 || t.discountPercent <= 0)
          ..sort((a, b) => a.minQty.compareTo(b.minQty));
    final moq = (m['minOrderQty'] as num?)?.toInt() ?? 1;
    return DealerPricing(minOrderQty: moq < 1 ? 1 : moq, tiers: tiers);
  }

  factory DealerPricing.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      DealerPricing.fromMap(d.data());

  Map<String, Object> toMap() => {
    'minOrderQty': minOrderQty,
    'tiers': [for (final t in tiers) t.toMap()],
  };

  /// Best tier discount (percent) for [qty] units; 0 when no tier applies.
  double discountFor(int qty) {
    var best = 0.0;
    for (final t in tiers) {
      if (qty >= t.minQty) best = t.discountPercent;
    }
    return best;
  }

  /// Next tier the dealer hasn't reached yet, for "add N more to save X%" hints.
  PriceTier? nextTier(int qty) {
    for (final t in tiers) {
      if (qty < t.minQty) return t;
    }
    return null;
  }
}

/// Price of one cart line. This is the single place pricing rules live:
/// cart, checkout and the saved order all use it.
class LinePrice {
  final int listUnitPrice; // retail, or wholesale for approved dealers
  final double discountPercent; // dealer tier discount
  final int unitPrice; // after discount
  final int qty;
  final bool belowMinimum; // dealer line under the minimum order quantity

  const LinePrice({
    required this.listUnitPrice,
    required this.discountPercent,
    required this.unitPrice,
    required this.qty,
    required this.belowMinimum,
  });

  int get total => unitPrice * qty;

  factory LinePrice.of(
    Product product,
    AppUser? user,
    int qty,
    DealerPricing pricing,
  ) {
    final list = product.priceFor(user);
    final dealer = user?.isApprovedDealer ?? false;
    final discount = dealer ? pricing.discountFor(qty) : 0.0;
    return LinePrice(
      listUnitPrice: list,
      discountPercent: discount,
      unitPrice: (list * (100 - discount) / 100).round(),
      qty: qty,
      belowMinimum: dealer && qty < pricing.minOrderQty,
    );
  }
}
