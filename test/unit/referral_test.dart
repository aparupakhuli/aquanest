import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:water_purifier_application/core/preferences.dart';
import 'package:water_purifier_application/core/widgets.dart';
import 'package:water_purifier_application/features/admin/referral_settings_dialog.dart';
import 'package:water_purifier_application/models/referral.dart';

import '../helpers.dart';

void main() {
  group('ReferralSettings', () {
    test('missing doc means no rewards', () {
      final s = ReferralSettings.fromMap(null);
      expect(s.refereePercent, 0);
      expect(s.referrerPercent, 0);
      expect(s.hasRewards, isFalse);
    });

    test('clamps to 0–90 like the server', () {
      final s = ReferralSettings.fromMap({
        'refereePercent': 150,
        'referrerPercent': -5,
      });
      expect(s.refereePercent, 90);
      expect(s.referrerPercent, 0);
    });

    test('round-trips through toMap', () {
      const s = ReferralSettings(refereePercent: 10, referrerPercent: 5);
      final back = ReferralSettings.fromMap(s.toMap());
      expect(back.refereePercent, 10);
      expect(back.referrerPercent, 5);
    });
  });

  group('coupons', () {
    test('couponDiscount rounds half away from zero (same as server)', () {
      expect(couponDiscount(2000, 10), 200);
      expect(couponDiscount(999, 12.5), 125); // 124.875
      expect(couponDiscount(0, 10), 0);
    });

    test('bestCoupon picks the highest percent', () {
      expect(bestCoupon(const []), isNull);
      const a = Coupon(id: 'a', percent: 5, reason: 'referral');
      const b = Coupon(id: 'b', percent: 10, reason: 'welcome');
      expect(bestCoupon(const [a, b])?.id, 'b');
    });

    test('normalizeReferralCode', () {
      expect(normalizeReferralCode(' ab-12 cd '), 'AB12CD');
      expect(normalizeReferralCode('!!'), '');
    });

    test('formatPercent', () {
      expect(formatPercent(10), '10');
      expect(formatPercent(12.5), '12.5');
    });
  });

  group('admin reward input', () {
    test('parseRewardPercent', () {
      expect(parseRewardPercent(''), 0);
      expect(parseRewardPercent(' 10 '), 10);
      expect(parseRewardPercent('12.5'), 12.5);
      expect(parseRewardPercent('91'), isNull);
      expect(parseRewardPercent('-1'), isNull);
      expect(parseRewardPercent('abc'), isNull);
    });
  });

  group('theme mode preference', () {
    test('defaults to system, saves and restores the choice', () async {
      final first = ProviderContainer(overrides: [await prefsOverride()]);
      addTearDown(first.dispose);
      expect(first.read(themeModeProvider), ThemeMode.system);
      await first.read(themeModeProvider.notifier).set(ThemeMode.dark);
      expect(first.read(themeModeProvider), ThemeMode.dark);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('themeMode'), 'dark');

      // A fresh start reads the saved value.
      final second = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(second.dispose);
      expect(second.read(themeModeProvider), ThemeMode.dark);
    });

    test('unknown saved value falls back to system', () async {
      final c = ProviderContainer(
        overrides: [
          await prefsOverride({'themeMode': 'sepia'}),
        ],
      );
      addTearDown(c.dispose);
      expect(c.read(themeModeProvider), ThemeMode.system);
    });
  });
}
