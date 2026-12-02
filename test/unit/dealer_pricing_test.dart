import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_application/core/providers.dart';
import 'package:water_purifier_application/models/dealer_pricing.dart';

import '../helpers.dart';

const terms = DealerPricing(
  minOrderQty: 5,
  tiers: [PriceTier(10, 5), PriceTier(25, 8), PriceTier(50, 12.5)],
);

void main() {
  group('DealerPricing', () {
    test('discountFor picks the highest tier reached', () {
      expect(terms.discountFor(1), 0);
      expect(terms.discountFor(9), 0);
      expect(terms.discountFor(10), 5);
      expect(terms.discountFor(24), 5);
      expect(terms.discountFor(25), 8);
      expect(terms.discountFor(500), 12.5);
    });

    test('nextTier is the first tier not yet reached', () {
      expect(terms.nextTier(3)?.minQty, 10);
      expect(terms.nextTier(10)?.minQty, 25);
      expect(terms.nextTier(50), isNull);
    });

    test('fromMap sorts tiers, drops invalid ones and clamps the minimum', () {
      final p = DealerPricing.fromMap({
        'minOrderQty': 0,
        'tiers': [
          {'minQty': 25, 'discountPercent': 8},
          {'minQty': 10, 'discountPercent': 5},
          {'minQty': 0, 'discountPercent': 3}, // invalid qty
          {'minQty': 5, 'discountPercent': 0}, // no discount
          'garbage',
        ],
      });
      expect(p.minOrderQty, 1);
      expect([for (final t in p.tiers) t.minQty], [10, 25]);
    });

    test('fromMap(null) and toMap round-trip', () {
      expect(DealerPricing.fromMap(null).minOrderQty, 1);
      final back = DealerPricing.fromMap(terms.toMap());
      expect(back.minOrderQty, 5);
      expect(back.discountFor(60), 12.5);
    });
  });

  group('LinePrice', () {
    final product = makeProduct(retail: 1000, wholesale: 800);

    test('customers pay retail with no tiers or minimum', () {
      final l = LinePrice.of(product, customer, 60, terms);
      expect(l.unitPrice, 1000);
      expect(l.discountPercent, 0);
      expect(l.belowMinimum, isFalse);
      expect(l.total, 60000);
    });

    test('pending dealers are treated like customers', () {
      final l = LinePrice.of(product, pendingDealer, 1, terms);
      expect(l.unitPrice, 1000);
      expect(l.belowMinimum, isFalse);
    });

    test('approved dealers get wholesale, tier discount and the minimum', () {
      final small = LinePrice.of(product, approvedDealer, 3, terms);
      expect(small.listUnitPrice, 800);
      expect(small.unitPrice, 800);
      expect(small.belowMinimum, isTrue);

      final bulk = LinePrice.of(product, approvedDealer, 25, terms);
      expect(bulk.discountPercent, 8);
      expect(bulk.unitPrice, 736); // 800 × 0.92
      expect(bulk.total, 736 * 25);
      expect(bulk.belowMinimum, isFalse);
    });

    test('discounted unit price is rounded to whole rupees', () {
      final odd = makeProduct(retail: 999, wholesale: 799);
      // 799 × 0.875 = 699.125
      expect(LinePrice.of(odd, approvedDealer, 50, terms).unitPrice, 699);
    });
  });

  group('cart providers with dealer terms', () {
    ProviderContainer make(user) {
      final c = ProviderContainer(
        overrides: [
          ...baseOverrides(pricing: terms),
          userOverride(user),
        ],
      );
      addTearDown(c.dispose);
      // Riverpod 3 pauses providers without listeners.
      c.listen(cartLinesProvider, (_, _) {});
      c.listen(startQtyProvider, (_, _) {});
      c.listen(dealerPricingProvider, (_, _) {});
      return c;
    }

    Future<void> settle(ProviderContainer c) async {
      await c.read(appUserProvider.future);
      await c.read(dealerPricingProvider.future);
    }

    test('dealer total applies tiers and flags lines below minimum', () async {
      final c = make(approvedDealer);
      await settle(c);
      final cart = c.read(cartProvider.notifier);
      cart.setQty(makeProduct(id: 'a', wholesale: 800), 25);
      cart.setQty(makeProduct(id: 'b', wholesale: 100), 2);
      expect(c.read(cartTotalProvider), 736 * 25 + 100 * 2);
      expect(c.read(cartBelowMinimumProvider), isTrue);
      cart.setQty(makeProduct(id: 'b', wholesale: 100), 5);
      expect(c.read(cartBelowMinimumProvider), isFalse);
    });

    test('customer total ignores dealer terms', () async {
      final c = make(customer);
      await settle(c);
      c.read(cartProvider.notifier).setQty(makeProduct(retail: 1000), 60);
      expect(c.read(cartTotalProvider), 60000);
      expect(c.read(cartBelowMinimumProvider), isFalse);
    });

    test('startQty is the dealer minimum, 1 for customers', () async {
      final dealer = make(approvedDealer);
      await settle(dealer);
      expect(dealer.read(startQtyProvider), 5);
      final cust = make(customer);
      await settle(cust);
      expect(cust.read(startQtyProvider), 1);
    });

    test('addOrStart starts at the minimum, then adds one', () async {
      final c = make(approvedDealer);
      await settle(c);
      final p = makeProduct();
      final cart = c.read(cartProvider.notifier);
      cart.addOrStart(p, c.read(startQtyProvider));
      expect(c.read(cartProvider)[p.id]!.qty, 5);
      cart.addOrStart(p, c.read(startQtyProvider));
      expect(c.read(cartProvider)[p.id]!.qty, 6);
    });

    test('setQty to 0 and negative steps remove the line', () async {
      final c = make(customer);
      await settle(c);
      final p = makeProduct();
      final cart = c.read(cartProvider.notifier);
      cart.setQty(p, 3);
      cart.add(p, by: -10);
      expect(c.read(cartProvider), isEmpty);
      cart.setQty(p, 2);
      cart.setQty(p, 0);
      expect(c.read(cartProvider), isEmpty);
    });
  });
}
