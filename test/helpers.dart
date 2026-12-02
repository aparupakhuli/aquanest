import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:water_purifier_application/core/preferences.dart';
import 'package:water_purifier_application/core/providers.dart';
import 'package:water_purifier_application/core/theme.dart';
import 'package:water_purifier_application/models/app_order.dart';
import 'package:water_purifier_application/models/app_user.dart';
import 'package:water_purifier_application/models/dealer_pricing.dart';
import 'package:water_purifier_application/models/product.dart';
import 'package:water_purifier_application/models/referral.dart';

Product makeProduct({
  String id = 'p1',
  String name = 'Aqua Pure RO',
  String category = 'Purifier',
  String description = 'A great purifier',
  int retail = 10000,
  int wholesale = 8000,
  int stock = 5,
  String imageUrl = '',
}) => Product(
  id: id,
  name: name,
  category: category,
  imageUrl: imageUrl,
  description: description,
  retailPrice: retail,
  wholesalePrice: wholesale,
  stock: stock,
);

const customer = AppUser(uid: 'c1', name: 'Cathy Customer', email: 'c@x.com');
const approvedDealer = AppUser(
  uid: 'd1',
  name: 'Dan Dealer',
  email: 'd@x.com',
  role: 'dealer',
  dealerStatus: 'approved',
);
const pendingDealer = AppUser(
  uid: 'd2',
  name: 'Pat Pending',
  email: 'p@x.com',
  role: 'dealer',
  dealerStatus: 'pending',
);
const rejectedDealer = AppUser(
  uid: 'd3',
  name: 'Rex Rejected',
  email: 'r@x.com',
  role: 'dealer',
  dealerStatus: 'rejected',
);

AppOrder makeOrder({
  String status = 'placed',
  int total = 12999,
  String paymentMethod = 'cod',
}) => AppOrder(
  id: 'o1',
  userId: 'c1',
  userName: 'Cathy',
  userEmail: 'c@x.com',
  role: 'customer',
  status: status,
  paymentMethod: paymentMethod,
  paymentId: '',
  address: '1 Main St',
  total: total,
  items: const [
    {'name': 'Aqua Pure RO', 'qty': 2, 'unitPrice': 6000},
  ],
  createdAt: DateTime(2026, 12, 2),
);

Override userOverride(AppUser? u) =>
    appUserProvider.overrideWith((ref) => Stream.value(u));

Override productsOverride(List<Product> l) =>
    productsProvider.overrideWith((ref) => Stream.value(l));

Override ordersOverride(List<AppOrder> l) =>
    myOrdersProvider.overrideWith((ref) => Stream.value(l));

/// Phone-sized surface; resets automatically at teardown.
void usePhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Providers that would otherwise reach Firebase: signed out, no dealer terms.
List<Override> baseOverrides({
  DealerPricing pricing = DealerPricing.none,
  ReferralSettings referral = ReferralSettings.none,
  List<Coupon> coupons = const [],
}) => [
  authStateProvider.overrideWith((ref) => Stream.value(null)),
  dealerPricingProvider.overrideWith((ref) => Stream.value(pricing)),
  referralSettingsProvider.overrideWith((ref) => Stream.value(referral)),
  myCouponsProvider.overrideWith((ref) => Stream.value(coupons)),
];

/// In-memory SharedPreferences seeded with [values].
Future<Override> prefsOverride([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues(values);
  return sharedPreferencesProvider.overrideWithValue(
    await SharedPreferences.getInstance(),
  );
}

Future<void> pumpApp(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
  DealerPricing pricing = DealerPricing.none,
  ReferralSettings referral = ReferralSettings.none,
  List<Coupon> coupons = const [],
  Brightness brightness = Brightness.light,
}) async {
  usePhoneSurface(tester);
  final prefs = await prefsOverride();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...baseOverrides(
          pricing: pricing,
          referral: referral,
          coupons: coupons,
        ),
        prefs,
        ...overrides,
      ],
      child: MaterialApp(theme: buildAppTheme(brightness), home: child),
    ),
  );
  await tester.pumpAndSettle();
}
