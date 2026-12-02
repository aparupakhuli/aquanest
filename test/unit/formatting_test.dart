import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_application/core/theme.dart';
import 'package:water_purifier_application/core/widgets.dart';
import 'package:water_purifier_application/models/app_order.dart';
import 'package:water_purifier_application/models/app_user.dart';

import '../helpers.dart';

void main() {
  group('rupees', () {
    final cases = <num, String>{
      0: '₹0',
      999: '₹999',
      1000: '₹1,000',
      12999: '₹12,999',
      100000: '₹1,00,000',
      123456: '₹1,23,456',
      10000000: '₹1,00,00,000',
      -500: '-₹500',
      -123456: '-₹1,23,456',
      12.6: '₹13',
    };
    cases.forEach((input, expected) {
      test('$input -> $expected', () => expect(rupees(input), expected));
    });
  });

  group('formatDate', () {
    test('null is Just now', () => expect(formatDate(null), 'Just now'));
    test('date only', () {
      expect(formatDate(DateTime(2026, 12, 2, 14, 5)), '2 Dec 2026');
    });
    test('with time pads minutes', () {
      expect(
        formatDate(DateTime(2026, 1, 9, 7, 5), time: true),
        '9 Jan 2026, 07:05',
      );
    });
  });

  group('errorMessage', () {
    test('plain object uses toString', () {
      expect(errorMessage('boom'), 'boom');
      expect(errorMessage(Exception('x')), 'Exception: x');
    });
    test('FirebaseException with message', () {
      expect(
        errorMessage(FirebaseException(plugin: 'p', code: 'c', message: 'msg')),
        'msg',
      );
    });
    test('FirebaseException without message falls back to code', () {
      expect(
        errorMessage(FirebaseException(plugin: 'p', code: 'permission-denied')),
        'permission-denied',
      );
    });
  });

  group('Product.priceFor / AppUser', () {
    final p = makeProduct(retail: 10000, wholesale: 8000);
    test('null user pays retail', () => expect(p.priceFor(null), 10000));
    test('customer pays retail', () => expect(p.priceFor(customer), 10000));
    test('pending dealer pays retail', () {
      expect(p.priceFor(pendingDealer), 10000);
    });
    test('approved dealer pays wholesale', () {
      expect(p.priceFor(approvedDealer), 8000);
    });
    test('isApprovedDealer requires dealer role and approved status', () {
      expect(approvedDealer.isApprovedDealer, isTrue);
      expect(pendingDealer.isApprovedDealer, isFalse);
      expect(customer.isApprovedDealer, isFalse);
      const odd = AppUser(
        uid: 'u',
        name: 'n',
        email: 'e',
        dealerStatus: 'approved',
      );
      expect(odd.isApprovedDealer, isFalse);
    });
  });

  group('AppOrder.paymentLabel', () {
    final labels = {
      'cod': 'Cash on delivery',
      'razorpay': 'Paid online',
      'razorpay_test_simulated': 'Paid online (test)',
      'upi': 'upi',
      '': '',
    };
    labels.forEach((m, l) {
      test('"$m" -> "$l"', () {
        final AppOrder o = makeOrder(paymentMethod: m);
        expect(o.paymentLabel, l);
      });
    });
  });

  group('category styling', () {
    test('known categories have distinct icons', () {
      final icons = categories.map(categoryIcon).toSet();
      expect(icons.length, categories.length);
    });
    test('unknown falls back to the generic icon and tint', () {
      expect(categoryIcon('Mystery'), Icons.category_outlined);
      expect(categoryIcon(''), Icons.category_outlined);
      for (final p in [AppPalette.light, AppPalette.dark]) {
        expect(p.tintFor('Mystery'), p.categoryTints.last);
        expect(p.tintFor('Pump'), p.categoryTints[2]);
      }
    });
    test('light and dark palettes cover every category', () {
      expect(AppPalette.light.categoryTints.length, categories.length + 1);
      expect(AppPalette.dark.categoryTints.length, categories.length + 1);
    });
  });
}
