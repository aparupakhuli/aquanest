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
```

## Architecture

- **State:** Riverpod. Every provider is in `lib/core/providers.dart`. Firestore is read directly inside `StreamProvider`s there, not through a repository layer. Writes go through the services in `lib/services/`, though some screens (`service_screen.dart`, `admin_screen.dart`) write to Firestore directly.
- **Routing:** go_router in `lib/core/router.dart`. The router owns role-based access. A `ValueNotifier` refreshes it whenever `authStateProvider` or `appUserProvider` changes. `redirect` sends users to `/splash` while loading, to `/login` when signed out, and otherwise by `users/{uid}.role`:
  - `admin` → `/admin`
  - approved `dealer` → `/dealer`
  - unapproved `dealer` → `/pending`
  - everyone else → `/home`
  
  Customers and dealers share `CatalogScreen`. Screens below the catalog (cart, checkout, orders, service) open with `Navigator.push`, not go_router routes.
- **Roles and pricing:** `AuthService.register` creates the `users/{uid}` doc with `role` (`customer`/`dealer`) and `dealerStatus` (`none`/`pending`, which admin sets to `approved`). `Product.priceFor(user)` returns `wholesalePrice` for approved dealers and `retailPrice` for everyone else. Always price through `priceFor`.
- **Orders:** `OrderService.placeOrder` copies each item's unit price into the order doc, so later price changes don't alter old orders. Prices are whole rupees stored as `int`. `paymentMethod` is `'razorpay'` or `'cod'`. Checkout uses the Razorpay SDK, and `kRazorpayKeyId` in `checkout_screen.dart` is a placeholder test key.
- **Firestore collections:** `users`, `products`, `orders`, `serviceRequests`. Queries avoid `orderBy` combined with `where`, so no composite indexes are needed: lists are sorted by `createdAt` on the client. Keep that pattern, or add the index. Firestore rules are not stored in this repo.
- **Seeding:** `SeedService.seed()` writes the product catalogue in one batch. Doc ids are slugs of the product names. Wholesale price is 80% of retail. `imageUrl` is empty and meant to be filled after a Cloudinary upload. It runs from the admin screen.

## Known inconsistencies (check before relying on them)

- `router.dart` defines its own temporary `AdminScreen`, which only has a seed button, and the `/admin` route uses that one. The full admin UI, with orders, dealers and service tabs, is in `lib/features/admin/admin_screen.dart`. It is a separate class with the same name and isn't wired to the router yet.
- `checkout_screen.dart` imports `razorpay_flutter`, but that package is missing from `pubspec.yaml`.
- `test/widget_test.dart` is still the Flutter counter template and refers to `MyApp`, which doesn't exist. The real root widget is `App`, and it needs `ProviderScope` and Firebase. The test won't compile until it is rewritten.
