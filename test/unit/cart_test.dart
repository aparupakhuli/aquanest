import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_application/core/providers.dart';
import 'package:water_purifier_application/models/app_user.dart';

import '../helpers.dart';

void main() {
  final a = makeProduct(id: 'a', retail: 1000, wholesale: 800);
  final b = makeProduct(id: 'b', retail: 250, wholesale: 200);

  ProviderContainer make([AppUser? user]) {
    final c = ProviderContainer(overrides: [userOverride(user)]);
    addTearDown(c.dispose);
    // Riverpod 3 pauses listener-less providers; keep the user stream active.
    c.listen(appUserProvider, (_, _) {});
    return c;
  }

  group('CartNotifier', () {
    test('starts empty', () {
      final c = make();
      expect(c.read(cartProvider), isEmpty);
      expect(c.read(cartCountProvider), 0);
    });

    test('add increments quantity', () {
      final c = make();
      final n = c.read(cartProvider.notifier);
      n.add(a);
      n.add(a);
      n.add(b);
      expect(c.read(cartProvider)['a']!.qty, 2);
      expect(c.read(cartProvider)['b']!.qty, 1);
      expect(c.read(cartCountProvider), 3);
    });

    test('decrement lowers qty, removes at 1, ignores unknown id', () {
      final c = make();
      final n = c.read(cartProvider.notifier);
      n.add(a);
      n.add(a);
      n.decrement('a');
      expect(c.read(cartProvider)['a']!.qty, 1);
      n.decrement('a');
      expect(c.read(cartProvider).containsKey('a'), isFalse);
      n.decrement('zzz');
      expect(c.read(cartProvider), isEmpty);
    });

    test('clear empties cart', () {
      final c = make();
      final n = c.read(cartProvider.notifier);
      n.add(a);
      n.add(b);
      n.clear();
      expect(c.read(cartProvider), isEmpty);
      expect(c.read(cartCountProvider), 0);
    });
  });

  group('cartTotalProvider', () {
    test('no user resolved yet / null user uses retail', () async {
      final c = make(null);
      await c.read(appUserProvider.future);
      c.read(cartProvider.notifier)
        ..add(a)
        ..add(a)
        ..add(b);
      expect(c.read(cartTotalProvider), 2250);
    });

    test('customer pays retail', () async {
      final c = make(customer);
      await c.read(appUserProvider.future);
      c.read(cartProvider.notifier)
        ..add(a)
        ..add(a)
        ..add(b);
      expect(c.read(cartTotalProvider), 2250);
    });

    test('pending dealer pays retail', () async {
      final c = make(pendingDealer);
      await c.read(appUserProvider.future);
      c.read(cartProvider.notifier).add(a);
      expect(c.read(cartTotalProvider), 1000);
    });

    test('approved dealer pays wholesale', () async {
      final c = make(approvedDealer);
      await c.read(appUserProvider.future);
      c.read(cartProvider.notifier)
        ..add(a)
        ..add(a)
        ..add(b);
      expect(c.read(cartTotalProvider), 1800);
    });
  });
}
