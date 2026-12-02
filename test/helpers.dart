import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_application/core/providers.dart';
import 'package:water_purifier_application/core/theme.dart';
import 'package:water_purifier_application/models/app_order.dart';
import 'package:water_purifier_application/models/app_user.dart';
import 'package:water_purifier_application/models/dealer_pricing.dart';
import 'package:water_purifier_application/models/product.dart';

Product makeProduct({
  String id = 'p1',
  String name = 'Aqua Pure RO',
  String category = 'Purifier',
  String description = 'A great purifier',
  int retail = 10000,
  int wholesale = 8000,
  int stock = 5,
}) => Product(
  id: id,
  name: name,
  category: category,
  imageUrl: '',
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
List<Override> baseOverrides({DealerPricing pricing = DealerPricing.none}) => [
  authStateProvider.overrideWith((ref) => Stream.value(null)),
  dealerPricingProvider.overrideWith((ref) => Stream.value(pricing)),
];

Future<void> pumpApp(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
  DealerPricing pricing = DealerPricing.none,
}) async {
  usePhoneSurface(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...baseOverrides(pricing: pricing),
        ...overrides,
      ],
      child: MaterialApp(theme: buildAppTheme(), home: child),
    ),
  );
  await tester.pumpAndSettle();
}
