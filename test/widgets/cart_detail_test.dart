import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_application/core/image_lightbox.dart';
import 'package:water_purifier_application/core/widgets.dart';
import 'package:water_purifier_application/core/providers.dart';
import 'package:water_purifier_application/features/customer/cart_screen.dart';
import 'package:water_purifier_application/features/customer/product_detail_screen.dart';

import '../helpers.dart';

void main() {
  final p = makeProduct(
    id: 'p1',
    name: 'Aqua Pure RO',
    retail: 1000,
    wholesale: 800,
    stock: 7,
  );

  ProviderContainer containerOf(WidgetTester t, Type screen) =>
      ProviderScope.containerOf(t.element(find.byType(screen)));

  group('CartScreen', () {
    testWidgets('empty state', (t) async {
      await pumpApp(t, const CartScreen(), overrides: [userOverride(customer)]);
      expect(find.text('Your cart is empty'), findsOneWidget);
      expect(find.text('Start shopping'), findsOneWidget);
      expect(find.text('Checkout'), findsNothing);
    });

    testWidgets('shows items and total; stepper changes qty and removes', (
      t,
    ) async {
      await pumpApp(t, const CartScreen(), overrides: [userOverride(customer)]);
      final c = containerOf(t, CartScreen);
      c.read(cartProvider.notifier)
        ..add(p)
        ..add(p);
      await t.pumpAndSettle();
      expect(find.text('Aqua Pure RO'), findsOneWidget);
      expect(find.text('₹1,000 each'), findsOneWidget);
      expect(find.text('Total · 2 items'), findsOneWidget);
      expect(find.text('₹2,000'), findsNWidgets(2)); // row + total

      await t.tap(find.byTooltip('Increase'));
      await t.pumpAndSettle();
      expect(find.text('Total · 3 items'), findsOneWidget);
      expect(find.text('₹3,000'), findsNWidgets(2));

      await t.tap(find.byTooltip('Decrease'));
      await t.tap(find.byTooltip('Decrease'));
      await t.pumpAndSettle();
      expect(find.text('Total · 1 item'), findsOneWidget);
      expect(find.byTooltip('Remove'), findsOneWidget);

      await t.tap(find.byTooltip('Remove'));
      await t.pumpAndSettle();
      expect(find.text('Your cart is empty'), findsOneWidget);
    });

    testWidgets('dealer sees wholesale pricing', (t) async {
      await pumpApp(
        t,
        const CartScreen(),
        overrides: [userOverride(approvedDealer)],
      );
      containerOf(t, CartScreen).read(cartProvider.notifier).add(p);
      await t.pumpAndSettle();
      expect(find.text('₹800 each'), findsOneWidget);
    });
  });

  group('ProductDetailScreen', () {
    testWidgets('shows description and stock; add swaps to stepper', (t) async {
      await pumpApp(
        t,
        ProductDetailScreen(product: p),
        overrides: [userOverride(customer)],
      );
      expect(find.text('A great purifier'), findsOneWidget);
      expect(find.text('7 in stock'), findsOneWidget);
      expect(find.text('PURIFIER'), findsOneWidget);
      expect(find.text('Add to cart'), findsOneWidget);

      await t.tap(find.text('Add to cart'));
      await t.pumpAndSettle();
      final c = containerOf(t, ProductDetailScreen);
      expect(c.read(cartCountProvider), 1);
      expect(find.text('Add to cart'), findsNothing);
      expect(find.text('View cart'), findsOneWidget);

      await t.tap(find.byTooltip('Increase'));
      await t.pumpAndSettle();
      expect(c.read(cartCountProvider), 2);
      expect(
        find.descendant(of: find.byType(QtyStepper), matching: find.text('2')),
        findsOneWidget,
      );

      // Removing the last unit brings "Add to cart" back.
      await t.tap(find.byTooltip('Decrease'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Remove'));
      await t.pumpAndSettle();
      expect(c.read(cartCountProvider), 0);
      expect(find.text('Add to cart'), findsOneWidget);
    });

    testWidgets('no zoom hint without a photo; lightbox opens with one', (
      t,
    ) async {
      await pumpApp(
        t,
        ProductDetailScreen(product: p),
        overrides: [userOverride(customer)],
      );
      expect(find.text('Tap to zoom'), findsNothing);

      await pumpApp(
        t,
        ProductDetailScreen(
          product: makeProduct(imageUrl: 'https://example.com/ro.png'),
        ),
        overrides: [userOverride(customer)],
      );
      expect(find.text('Tap to zoom'), findsOneWidget);
      await t.tap(find.byType(ProductImage));
      await t.pumpAndSettle();
      expect(find.byType(ImageLightbox), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      // The zoomable area fills the screen (regression: it was squeezed
      // into the top bar's height).
      expect(
        t.getSize(find.byType(InteractiveViewer)).height,
        greaterThan(600),
      );
      await t.tap(find.byTooltip('Close'));
      await t.pumpAndSettle();
      expect(find.byType(ImageLightbox), findsNothing);
    });

    testWidgets('empty description fallback and out of stock', (t) async {
      final oos = makeProduct(description: '', stock: 0);
      await pumpApp(
        t,
        ProductDetailScreen(product: oos),
        overrides: [userOverride(customer)],
      );
      expect(find.text('No description available.'), findsOneWidget);
      expect(find.text('Out of stock'), findsNWidgets(2)); // pill + button
      final btn = t.widget<ButtonStyleButton>(find.byType(FilledButton));
      expect(btn.onPressed, isNull);
    });

    testWidgets('dealer sees savings pill', (t) async {
      await pumpApp(
        t,
        ProductDetailScreen(product: p),
        overrides: [userOverride(approvedDealer)],
      );
      expect(find.text('Save ₹200'), findsOneWidget);
      expect(find.text('₹800'), findsOneWidget);
    });
  });
}
