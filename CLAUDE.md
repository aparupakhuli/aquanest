# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

AquaNest: a Flutter + Firebase store app for water purifiers, dispensers, pumps, filters and spares. It serves three roles: customer, dealer and admin. The Dart package name is still `water_purifier_application`, so imports use `package:water_purifier_application/...`. The Firebase project is `water-purifier-application`, and Android and iOS are configured in `lib/firebase_options.dart`.

## Commands

```bash
flutter pub get
flutter run                          # needs a device/emulator; Firebase is initialised in main()
flutter analyze                      # lints: package:flutter_lints/flutter.yaml
flutter test                         # all tests
flutter test test/widget_test.dart   # single file
flutter test --plain-name "<name>"   # single test by name
dart run flutter_launcher_icons      # regenerate launcher icons from assets/icon/icon.png
python make_icon.py                  # regenerate assets/icon/*.png (needs Pillow; .venv exists)
flutter build web --release

cd firebase-tests && npm run test:emulator   # Firestore rules tests (starts the emulator)
cd functions && npm test                     # Cloud Functions logic tests
cd tools && npm test                         # admin-script helper tests
firebase deploy --only firestore:rules       # .firebaserc points at water-purifier-application
```

## Architecture

- **State:** Riverpod. Every provider is in `lib/core/providers.dart`. Firestore is read directly inside `StreamProvider`s there, not through a repository layer. Writes go through the services in `lib/services/`, though some screens (`service_screen.dart`, `admin_screen.dart`) write to Firestore directly.
- **Routing:** go_router in `lib/core/router.dart`. The router owns role-based access. A `ValueNotifier` refreshes it whenever `authStateProvider` or `appUserProvider` changes. `redirect` sends users to `/splash` while loading, to `/login` when signed out, and otherwise by `users/{uid}.role`:
  - `admin` → `/admin`
  - approved `dealer` → `/dealer`
  - unapproved `dealer` → `/pending`
  - everyone else → `/home`
  
  `/home` and `/dealer` both open `HomeShell`.
- **Roles and pricing:** `AuthService.register` creates the `users/{uid}` doc with `role` (`customer`/`dealer`) and `dealerStatus` (`none`/`pending`, which admin sets to `approved`). `Product.priceFor(user)` returns `wholesalePrice` for approved dealers and `retailPrice` for everyone else. Always price through `priceFor`. Dealer bulk terms (minimum order quantity, tiered discounts) live in `settings/dealerPricing` (`models/dealer_pricing.dart`). A cart line's price comes from `LinePrice.of(product, user, qty, pricing)`, and the cart uses it through `cartLinesProvider` / `cartTotalProvider`. `functions/src/pricing.js` is a server copy of the same rules: change both together and keep their tests in sync.
- **Orders:** `OrderService.placeOrder` copies each item's unit price into the order doc, so later price changes don't alter old orders. Prices are whole rupees stored as `int`. `paymentMethod` is `'razorpay'`, `'cod'` or `'razorpay_test_simulated'`. On mobile, checkout uses the Razorpay SDK with the test key `kRazorpayKeyId`. On web, the plugin is missing, so checkout falls back to a simulated payment dialog.
- **Firestore collections:** `users`, `products`, `orders`, `serviceRequests`, `settings` (`dealerPricing`). Queries avoid `orderBy` combined with `where`, so no composite indexes are needed: lists are sorted by `createdAt` on the client. Keep that pattern, or add the index. Rules are in `firestore.rules` (deployed) with emulator tests in `firebase-tests/`. When you change what the app writes, update the rules and their tests too: the rules allow only specific keys and values (for example new orders must have `status: 'placed'` and the user's own `role`).
- **Seeding:** `SeedService.seed()` writes the product catalogue in one batch. Doc ids are slugs of the product names. Wholesale price is 80% of retail. `imageUrl` is empty and meant to be filled after a Cloudinary upload. It runs from the admin screen.

- **Cloud Functions** (`functions/`, Node 22, ESM, region `asia-south1`):
  - `onOrderCreated` re-prices the order and writes `priceCheck`/`expectedTotal`.
  - Order, service and dealer-status triggers send notifications through `src/channels.js`: FCM, EmailJS and TextBee.
  - Each channel turns itself off when its settings are empty. Secrets come from `defineSecret`, never from the app.
- **Referrals:** `models/referral.dart` (`ReferralSettings` in `settings/referral`, `Coupon` in `users/{uid}/coupons`). The `onUserCreated` function assigns `referralCode` (reserved in `referralCodes/{code}`) and turns `referredByCode` into `referredBy` plus a welcome coupon. Checkout applies `bestCoupon` and writes `subtotal`/`couponId`/`couponPercent`/`discount`/`total`. `onOrderCreated` redeems the coupon in a transaction, and the first `delivered` order rewards the referrer once (`referralRewarded`). The app never writes coupons, and the rules forbid it. `couponDiscount` must match `functions/src/pricing.js`.
- **Theme:** `AppColors` holds only the brand and status colours that work in both modes. Anything that changes between light and dark comes from `context.palette` (`AppPalette` theme extension in `core/theme.dart`). Never hard-code `Colors.white` for surfaces or text. Theme mode is saved in SharedPreferences (`core/preferences.dart`); `main()` loads it before `runApp` and overrides `sharedPreferencesProvider`. Use `Motion.of(context, …)` for animation durations so the OS reduce-motion setting is respected.
- **Push:** `services/push_service.dart` saves the device's FCM token to `users/{uid}.fcmTokens` (Android only) and removes it on logout.
- **Maps:** flutter_map with OpenStreetMap tiles and Nominatim (`services/geocoding_service.dart`). Search runs only on submit, to respect Nominatim's usage policy. Orders store an optional `location` GeoPoint.
- **Admin scripts** (`tools/`, firebase-admin with a service account set in `tools/.env`): `create-test-accounts.mjs` and `backfill-product-images.mjs` (Hugging Face → Cloudinary → `imageUrl`).

## UI conventions

- Colours, text styles and component themes live in `lib/core/theme.dart` (`AppColors`, `buildAppTheme()`, `categoryStyle()`). Products have no photos yet, so `ProductImage` shows a tinted tile with the category's icon.
- Reusable widgets and helpers are in `lib/core/widgets.dart`: `rupees()`, `formatDate()`, `errorMessage()`, `showToast()`, `Pill`/`StatusChip`, `BusyButton`, `BottomActionBar`, `EmptyState` and `AsyncListView`. Use these instead of writing new ones.
- Customers and dealers get `HomeShell`, which has bottom-nav tabs for Shop, Orders and Service. Each tab is built the first time it is opened. Cart, product detail and checkout open with `Navigator.push`.

## Tests

The tests don't need Firebase: they replace the stream providers through `ProviderScope` overrides (see `test/helpers.dart` → `pumpApp`, `userOverride`, `productsOverride`). Never let a test reach `FirebaseFirestore.instance` or `FirebaseAuth.instance`. `pumpApp` also provides in-memory SharedPreferences, coupons, referral settings and a `brightness:` switch for dark-mode tests. With Riverpod 3 in a bare `ProviderContainer`, call `container.listen(provider, ...)` before awaiting `.future`, because providers with no listener are paused.

## Known issues

`docs/code-review.md` lists the open bugs. The most serious: on web, checkout always uses the simulated payment, the Razorpay signature is never verified on a server, and stock is not enforced. Order prices are re-checked by a Cloud Function but only flagged, not rejected.
