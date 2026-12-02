import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_application/core/providers.dart';
import 'package:water_purifier_application/core/theme.dart';
import 'package:water_purifier_application/core/widgets.dart';
import 'package:water_purifier_application/features/auth/pending_screen.dart';
import 'package:water_purifier_application/features/customer/orders_screen.dart';

import '../helpers.dart';

void main() {
  group('OrdersScreen', () {
    testWidgets('empty state', (t) async {
      await pumpApp(t, const OrdersScreen(), overrides: [ordersOverride([])]);
      expect(find.text('No orders yet'), findsOneWidget);
    });

    testWidgets('order card with status chip and details', (t) async {
      await pumpApp(
        t,
        const OrdersScreen(),
        overrides: [
          ordersOverride([makeOrder(status: 'shipped')]),
        ],
      );
      expect(find.text('₹12,999'), findsOneWidget);
      expect(find.text('2 items · 2 Dec 2026'), findsOneWidget);
      expect(find.byType(StatusChip), findsOneWidget);
      expect(find.text('Shipped'), findsOneWidget);
      await t.tap(find.byType(ExpansionTile));
      await t.pumpAndSettle();
      expect(find.text('Aqua Pure RO  × 2'), findsOneWidget);
      expect(find.text('₹12,000'), findsOneWidget);
      expect(find.text('Cash on delivery'), findsOneWidget);
      expect(find.text('1 Main St'), findsOneWidget);
    });

    testWidgets('error state', (t) async {
      await pumpApp(
        t,
        const OrdersScreen(),
        overrides: [
          myOrdersProvider.overrideWith((ref) => Stream.error('bad')),
        ],
      );
      expect(find.text('Could not load'), findsOneWidget);
      expect(find.text('bad'), findsOneWidget);
    });
  });

  group('PendingScreen', () {
    testWidgets('pending dealer', (t) async {
      await pumpApp(
        t,
        const PendingScreen(),
        overrides: [userOverride(pendingDealer)],
      );
      expect(find.text('Approval pending'), findsOneWidget);
      expect(find.byIcon(Icons.hourglass_top_rounded), findsOneWidget);
    });

    testWidgets('rejected dealer', (t) async {
      await pumpApp(
        t,
        const PendingScreen(),
        overrides: [userOverride(rejectedDealer)],
      );
      expect(find.text('Dealer application rejected'), findsOneWidget);
      expect(find.byIcon(Icons.block), findsOneWidget);
      expect(find.textContaining('not approved'), findsOneWidget);
    });
  });

  group('core widgets', () {
    Future<void> pumpPlain(WidgetTester t, Widget w) async {
      await t.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: w),
        ),
      );
    }

    testWidgets('StatusChip capitalises and colours', (t) async {
      Color colorOf(WidgetTester t) => t.widget<Pill>(find.byType(Pill)).color;
      await pumpPlain(t, const StatusChip('delivered'));
      expect(find.text('Delivered'), findsOneWidget);
      expect(colorOf(t), AppColors.success);
      await pumpPlain(t, const StatusChip('rejected'));
      expect(colorOf(t), AppColors.danger);
      await pumpPlain(t, const StatusChip('confirmed'));
      expect(colorOf(t), AppColors.accent);
      await pumpPlain(t, const StatusChip('placed'));
      expect(colorOf(t), AppColors.warning);
      await pumpPlain(t, const StatusChip(''));
      expect(find.text('-'), findsOneWidget);
    });

    testWidgets('Pill shows label and icon', (t) async {
      await pumpPlain(t, const Pill('Hi', color: Colors.red, icon: Icons.add));
      expect(find.text('Hi'), findsOneWidget);
      expect(find.byIcon(Icons.add), findsOneWidget);
    });

    testWidgets('EmptyState shows title, message, action', (t) async {
      await pumpPlain(
        t,
        const EmptyState(
          icon: Icons.inbox,
          title: 'T',
          message: 'M',
          action: Text('A'),
        ),
      );
      expect(find.text('T'), findsOneWidget);
      expect(find.text('M'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
    });
  });
}
