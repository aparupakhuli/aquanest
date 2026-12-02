import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_application/core/preferences.dart';
import 'package:water_purifier_application/core/providers.dart';
import 'package:water_purifier_application/core/theme.dart';
import 'package:water_purifier_application/core/widgets.dart';
import 'package:water_purifier_application/features/auth/login_screen.dart';
import 'package:water_purifier_application/features/customer/account_sheet.dart';
import 'package:water_purifier_application/features/customer/catalog_screen.dart';
import 'package:water_purifier_application/features/customer/checkout_screen.dart';
import 'package:water_purifier_application/features/customer/orders_screen.dart';
import 'package:water_purifier_application/models/app_order.dart';
import 'package:water_purifier_application/models/app_user.dart';
import 'package:water_purifier_application/models/referral.dart';

import '../helpers.dart';

const rewards = ReferralSettings(refereePercent: 10, referrerPercent: 5);
const welcome = Coupon(id: 'welcome', percent: 10, reason: 'welcome');
const cara = AppUser(
  uid: 'c1',
  name: 'Cara Customer',
  email: 'cara@x.com',
  referralCode: 'CARA123',
);

ProviderContainer containerOf(WidgetTester t, Type screen) =>
    ProviderScope.containerOf(t.element(find.byType(screen)));

void main() {
  group('Checkout with a referral coupon', () {
    Future<ProviderContainer> pumpCheckout(WidgetTester t) async {
      await pumpApp(
        t,
        const CheckoutScreen(),
        coupons: const [welcome],
        overrides: [userOverride(cara)],
      );
      final c = containerOf(t, CheckoutScreen);
      c.read(cartProvider.notifier).setQty(makeProduct(retail: 10000), 2);
      await t.pumpAndSettle();
      return c;
    }

    testWidgets('best coupon is applied and can be switched off', (t) async {
      await pumpCheckout(t);
      expect(find.text('10% off this order'), findsOneWidget);
      expect(find.text('Reward (10% off)'), findsOneWidget);
      expect(find.text('−₹2,000'), findsOneWidget);
      expect(find.text('Pay ₹18,000'), findsOneWidget);

      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(find.text('Reward (10% off)'), findsNothing);
      expect(find.text('Pay ₹20,000'), findsOneWidget);
    });

    testWidgets('no coupon card without coupons', (t) async {
      await pumpApp(t, const CheckoutScreen(), overrides: [userOverride(cara)]);
      expect(find.textContaining('% off this order'), findsNothing);
    });
  });

  group('Account sheet', () {
    testWidgets('shows the code, the offer and unused rewards', (t) async {
      await pumpApp(
        t,
        const Scaffold(body: AccountSheet()),
        referral: rewards,
        coupons: const [welcome],
        overrides: [userOverride(cara)],
      );
      expect(find.text('CARA123'), findsOneWidget);
      expect(
        find.text(
          'Friends get 10% off their first order, and you get 5% off once '
          'it is delivered.',
        ),
        findsOneWidget,
      );
      expect(find.text('10% off · welcome offer'), findsOneWidget);
      expect(find.byTooltip('Copy code'), findsOneWidget);
      expect(find.byTooltip('Share code'), findsOneWidget);
    });

    testWidgets('explains a code that is still being created', (t) async {
      await pumpApp(
        t,
        const Scaffold(body: AccountSheet()),
        overrides: [userOverride(customer)],
      );
      expect(
        find.text('Your code is being created. Check back in a minute.'),
        findsOneWidget,
      );
      expect(
        find.text('Share your code with friends who need clean water.'),
        findsOneWidget,
      );
    });

    testWidgets('appearance selector switches and saves the theme', (t) async {
      await pumpApp(
        t,
        const Scaffold(body: AccountSheet()),
        overrides: [userOverride(cara)],
      );
      final c = containerOf(t, AccountSheet);
      expect(c.read(themeModeProvider), ThemeMode.system);
      await t.tap(find.text('Dark'));
      await t.pumpAndSettle();
      expect(c.read(themeModeProvider), ThemeMode.dark);
      expect(c.read(sharedPreferencesProvider).getString('themeMode'), 'dark');
    });
  });

  testWidgets('order card shows the referral reward', (t) async {
    await pumpApp(
      t,
      Scaffold(
        body: OrderCard(
          order: AppOrder(
            id: 'o1',
            userId: 'c1',
            userName: 'Cara',
            userEmail: 'cara@x.com',
            role: 'customer',
            status: 'placed',
            paymentMethod: 'cod',
            paymentId: '',
            address: '1 Main St',
            total: 18000,
            discount: 2000,
            couponPercent: 10,
            items: const [
              {'productId': 'p1', 'name': 'RO', 'qty': 2, 'unitPrice': 10000},
            ],
          ),
        ),
      ),
    );
    await t.tap(find.text('₹18,000'));
    await t.pumpAndSettle();
    expect(find.text('Referral reward (10% off)'), findsOneWidget);
    expect(find.text('−₹2,000'), findsOneWidget);
  });

  testWidgets('sign-up form has an optional referral code field', (t) async {
    await pumpApp(t, const LoginScreen());
    expect(find.text('Referral code (optional)'), findsNothing);
    await t.tap(find.text('Create account').last);
    await t.pumpAndSettle();
    expect(find.text('Referral code (optional)'), findsOneWidget);
  });

  group('Dark mode', () {
    testWidgets('catalog renders with the dark palette', (t) async {
      await pumpApp(
        t,
        const Scaffold(body: CatalogScreen()),
        brightness: Brightness.dark,
        overrides: [
          userOverride(cara),
          productsOverride([makeProduct()]),
        ],
      );
      final ctx = t.element(find.byType(CatalogScreen));
      expect(Theme.of(ctx).brightness, Brightness.dark);
      expect(ctx.palette.background, AppPalette.dark.background);
      // Product tile uses the dark category tint, not the light one.
      final tile = t.widget<ColoredBox>(
        find.descendant(
          of: find.byType(ProductImage),
          matching: find.byType(ColoredBox),
        ),
      );
      expect(tile.color, AppPalette.dark.tintFor('Purifier'));
      // Primary text flips to light ink.
      expect(Theme.of(ctx).textTheme.titleMedium?.color, AppPalette.dark.ink);
    });

    test('every palette colour differs between light and dark', () {
      const l = AppPalette.light, d = AppPalette.dark;
      for (final (a, b) in [
        (l.ink, d.ink),
        (l.inkMuted, d.inkMuted),
        (l.background, d.background),
        (l.card, d.card),
        (l.surface, d.surface),
        (l.border, d.border),
        (l.accentSoft, d.accentSoft),
      ]) {
        expect(a, isNot(b));
      }
    });
  });
}
