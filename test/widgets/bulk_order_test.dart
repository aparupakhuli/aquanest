import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_application/core/providers.dart';
import 'package:water_purifier_application/features/customer/cart_screen.dart';
import 'package:water_purifier_application/features/customer/map_picker_screen.dart';
import 'package:water_purifier_application/features/customer/orders_screen.dart';
import 'package:water_purifier_application/models/app_order.dart';
import 'package:water_purifier_application/models/dealer_pricing.dart';
import 'package:water_purifier_application/services/geocoding_service.dart';

import '../helpers.dart';

const terms = DealerPricing(minOrderQty: 5, tiers: [PriceTier(10, 5)]);

ProviderContainer containerOf(WidgetTester t, Type screen) =>
    ProviderScope.containerOf(t.element(find.byType(screen)));

class FakeGeocoder extends GeocodingService {
  @override
  Future<List<Place>> search(String query) async => [
    const Place('Park Street, Kolkata', 22.55, 88.35),
  ];
  @override
  Future<String?> reverse(double lat, double lng) async => 'Tapped place';
}

void main() {
  group('Dealer cart', () {
    final p = makeProduct(retail: 1000, wholesale: 800);

    testWidgets('shows terms, blocks checkout below minimum, ±10 steps', (
      t,
    ) async {
      await pumpApp(
        t,
        const CartScreen(),
        pricing: terms,
        overrides: [userOverride(approvedDealer)],
      );
      containerOf(t, CartScreen).read(cartProvider.notifier).setQty(p, 2);
      await t.pumpAndSettle();

      expect(
        find.text(
          'Dealer terms · Minimum 5 units per product · 10+ units: 5% off',
        ),
        findsOneWidget,
      );
      expect(find.text('Minimum 5 units'), findsOneWidget);
      expect(find.text('Below minimum'), findsOneWidget);
      final checkout = t.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Below minimum'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(checkout.onPressed, isNull);

      await t.tap(find.byTooltip('Increase by 10'));
      await t.pumpAndSettle();
      // 12 units → tier reached: 800 × 0.95 = 760 each
      expect(find.text('₹760 each (5% bulk off ₹800)'), findsOneWidget);
      expect(find.text('₹9,120'), findsNWidgets(2)); // row + total
      expect(find.text('Checkout'), findsOneWidget);

      await t.tap(find.byTooltip('Decrease by 10'));
      await t.pumpAndSettle();
      expect(find.text('Minimum 5 units'), findsOneWidget);
    });

    testWidgets('shows how many more units reach the next tier', (t) async {
      await pumpApp(
        t,
        const CartScreen(),
        pricing: terms,
        overrides: [userOverride(approvedDealer)],
      );
      containerOf(t, CartScreen).read(cartProvider.notifier).setQty(p, 6);
      await t.pumpAndSettle();
      expect(find.text('Add 4 more for 5% off'), findsOneWidget);
    });

    testWidgets('tapping the quantity lets a dealer type an exact amount', (
      t,
    ) async {
      await pumpApp(
        t,
        const CartScreen(),
        pricing: terms,
        overrides: [userOverride(approvedDealer)],
      );
      final c = containerOf(t, CartScreen);
      c.read(cartProvider.notifier).setQty(p, 5);
      await t.pumpAndSettle();
      await t.tap(find.text('5'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '40');
      await t.tap(find.text('Set'));
      await t.pumpAndSettle();
      expect(c.read(cartProvider)[p.id]!.qty, 40);
    });

    testWidgets('customers see no dealer terms or bulk steps', (t) async {
      await pumpApp(
        t,
        const CartScreen(),
        pricing: terms,
        overrides: [userOverride(customer)],
      );
      containerOf(t, CartScreen).read(cartProvider.notifier).setQty(p, 2);
      await t.pumpAndSettle();
      expect(find.textContaining('Dealer terms'), findsNothing);
      expect(find.byTooltip('Increase by 10'), findsNothing);
      expect(find.text('Checkout'), findsOneWidget);
    });
  });

  group('Orders', () {
    AppOrder order({
      double? lat,
      bool mismatch = false,
      List<Map<String, dynamic>>? items,
    }) => AppOrder(
      id: 'o1',
      userId: 'd1',
      userName: 'Dan',
      userEmail: 'd@x.com',
      role: 'dealer',
      status: 'placed',
      paymentMethod: 'cod',
      paymentId: '',
      address: '1 Main St',
      total: 7600,
      items:
          items ??
          [
            {
              'productId': 'p1',
              'name': 'Aqua Pure RO',
              'qty': 10,
              'unitPrice': 760,
              'discountPercent': 5,
            },
          ],
      lat: lat,
      lng: lat == null ? null : 88.3,
      priceMismatch: mismatch,
    );

    testWidgets('card shows bulk discount, map link and price-check flag', (
      t,
    ) async {
      await pumpApp(
        t,
        Scaffold(body: OrderCard(order: order(lat: 22.5, mismatch: true))),
      );
      await t.tap(find.text('₹7,600'));
      await t.pumpAndSettle();
      expect(find.text('Aqua Pure RO  × 10  (−5% bulk)'), findsOneWidget);
      expect(find.text('Open in map'), findsOneWidget);
      expect(
        find.text('Price check failed: verify before shipping'),
        findsOneWidget,
      );
      expect(find.text('Reorder'), findsNothing); // no callback given
    });

    testWidgets('Reorder adds available items back to the cart', (t) async {
      await pumpApp(
        t,
        const OrdersScreen(),
        overrides: [
          userOverride(approvedDealer),
          productsOverride([
            makeProduct(id: 'p1'),
            makeProduct(id: 'p2', stock: 0),
          ]),
          ordersOverride([
            order(
              items: [
                {'productId': 'p1', 'name': 'A', 'qty': 10, 'unitPrice': 760},
                {'productId': 'p2', 'name': 'B', 'qty': 3, 'unitPrice': 100},
                {'productId': 'gone', 'name': 'C', 'qty': 1, 'unitPrice': 100},
              ],
            ),
          ]),
        ],
      );
      final c = containerOf(t, OrdersScreen);
      c.listen(productsProvider, (_, _) {});
      await t.tap(find.text('₹7,600'));
      await t.pumpAndSettle();
      await t.tap(find.text('Reorder'));
      await t.pumpAndSettle();
      expect(c.read(cartProvider).keys, ['p1']);
      expect(c.read(cartProvider)['p1']!.qty, 10);
      expect(
        find.text('Added 1 of 3 items (others are unavailable)'),
        findsOneWidget,
      );
    });
  });

  group('MapPickerScreen', () {
    testWidgets('search result pins the location and returns it', (t) async {
      PickedLocation? result;
      await pumpApp(
        t,
        Builder(
          builder: (context) => FilledButton(
            onPressed: () async =>
                result = await Navigator.of(context).push<PickedLocation>(
                  MaterialPageRoute(
                    builder: (_) => MapPickerScreen(geocoder: FakeGeocoder()),
                  ),
                ),
            child: const Text('open'),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(
        find.text('Search, use your location, or tap the map'),
        findsOneWidget,
      );

      await t.enterText(find.byType(TextField), 'park street');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pumpAndSettle();
      await t.tap(find.text('Park Street, Kolkata'));
      await t.pumpAndSettle();
      expect(find.text('Park Street, Kolkata'), findsOneWidget); // bottom bar

      await t.tap(find.text('Use this location'));
      await t.pumpAndSettle();
      expect(result?.address, 'Park Street, Kolkata');
      expect(result?.lat, 22.55);
      expect(result?.lng, 88.35);
    });
  });
}
