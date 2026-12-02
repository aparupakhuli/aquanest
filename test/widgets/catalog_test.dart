import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_application/core/providers.dart';
import 'package:water_purifier_application/features/customer/catalog_screen.dart';

import 'package:water_purifier_application/models/app_user.dart';
import '../helpers.dart';

void main() {
  final products = [
    makeProduct(id: 'p1', name: 'Aqua Pure RO', category: 'Purifier'),
    makeProduct(
      id: 'p2',
      name: 'Hot Cold Dispenser',
      category: 'Dispenser',
      retail: 5000,
      wholesale: 4000,
    ),
    makeProduct(
      id: 'p3',
      name: 'Sediment Filter',
      category: 'Filter',
      retail: 500,
      wholesale: 400,
      stock: 0,
    ),
  ];

  Future<void> pumpCatalog(WidgetTester t, {AppUser? user = customer}) =>
      pumpApp(
        t,
        const Scaffold(body: CatalogScreen()),
        overrides: [userOverride(user), productsOverride(products)],
      );

  testWidgets('renders all products and prices', (t) async {
    await pumpCatalog(t);
    expect(find.text('Aqua Pure RO'), findsOneWidget);
    expect(find.text('Hot Cold Dispenser'), findsOneWidget);
    expect(find.text('Sediment Filter'), findsOneWidget);
    expect(find.text('₹10,000'), findsOneWidget);
    expect(find.text('₹5,000'), findsOneWidget);
    expect(find.text('Hi, Cathy'), findsOneWidget);
    expect(find.text('Dealer'), findsNothing);
  });

  testWidgets('category chip filters', (t) async {
    await pumpCatalog(t);
    await t.ensureVisible(find.widgetWithText(ChoiceChip, 'Dispenser'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ChoiceChip, 'Dispenser'));
    await t.pumpAndSettle();
    expect(find.text('Hot Cold Dispenser'), findsOneWidget);
    expect(find.text('Aqua Pure RO'), findsNothing);
    await t.drag(find.byType(ChoiceChip).first, const Offset(600, 0));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ChoiceChip, 'All'));
    await t.pumpAndSettle();
    expect(find.text('Aqua Pure RO'), findsOneWidget);
  });

  testWidgets('search filters case-insensitively', (t) async {
    await pumpCatalog(t);
    await t.enterText(find.byType(TextField), 'SEDIMENT');
    await t.pumpAndSettle();
    expect(find.text('Sediment Filter'), findsOneWidget);
    expect(find.text('Aqua Pure RO'), findsNothing);
  });

  testWidgets('empty state when nothing matches', (t) async {
    await pumpCatalog(t);
    await t.enterText(find.byType(TextField), 'zzzz');
    await t.pumpAndSettle();
    expect(find.text('No products found'), findsOneWidget);
  });

  testWidgets('out-of-stock add button disabled', (t) async {
    await pumpCatalog(t);
    expect(find.text('Out of stock'), findsOneWidget);
    final btn = t.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.add).last,
    );
    expect(btn.onPressed, isNull);
    final ok = t.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.add).first,
    );
    expect(ok.onPressed, isNotNull);
  });

  testWidgets('tapping + increments cart badge', (t) async {
    await pumpCatalog(t);
    expect(find.byType(Badge), findsOneWidget);
    expect(t.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    await t.tap(find.byTooltip('Add to cart').first);
    await t.pump();
    await t.tap(find.byTooltip('Add to cart').first);
    await t.pump();
    final badge = t.widget<Badge>(find.byType(Badge));
    expect(badge.isLabelVisible, isTrue);
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('2')),
      findsOneWidget,
    );
    expect(find.text('Aqua Pure RO added to cart'), findsOneWidget);
  });

  testWidgets('approved dealer sees Dealer pill, wholesale and struck retail', (
    t,
  ) async {
    await pumpCatalog(t, user: approvedDealer);
    expect(find.text('Dealer'), findsOneWidget);
    expect(find.text('₹8,000'), findsOneWidget);
    final struck = t.widget<Text>(find.text('₹10,000'));
    expect(struck.style?.decoration, TextDecoration.lineThrough);
    expect(find.text('Wholesale prices\nfor your store'), findsOneWidget);
  });

  testWidgets('loading and error states', (t) async {
    await pumpApp(
      t,
      const Scaffold(body: CatalogScreen()),
      overrides: [
        userOverride(customer),
        productsProvider.overrideWith((ref) => Stream.error('nope')),
      ],
    );
    expect(find.text('Could not load products'), findsOneWidget);
  });

  testWidgets('cart provider shared with container', (t) async {
    await pumpCatalog(t);
    final c = ProviderScope.containerOf(t.element(find.byType(CatalogScreen)));
    expect(c.read(cartProvider), isEmpty);
  });
}
