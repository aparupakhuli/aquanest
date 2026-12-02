# AquaNest code review: bugs and structure

Scope: the features as implemented on 2026-12-02 (auth and roles, catalog, cart, checkout and payment, orders, service booking, admin). Line numbers refer to the code **before** the UI refresh. Items marked **[fixed]** have been fixed since (UI refresh, then the rules / bulk-order / notifications round). All other items are still open.

## How the app works (summary)

1. `main.dart` starts Firebase, then `ProviderScope`, then `MaterialApp.router(routerProvider)`.
2. `router.dart` redirects on every auth or profile change:
   - auth still loading → `/splash`
   - signed out → `/login`
   - signed in, `users/{uid}` doc not loaded yet → `/splash`
   - then by role: `admin` → `/admin`, approved `dealer` → `/dealer`, unapproved `dealer` → `/pending`, everyone else → `/home`
3. Register (`AuthService.register`) creates the Auth user and then writes `users/{uid}` with `role` and `dealerStatus`. Both values are chosen **by the client**.
4. Catalog: the `productsProvider` stream reads `products` ordered by `category`. Search and category filtering happen on the client. `Product.priceFor(user)` returns the wholesale price only for approved dealers.
5. Cart: an in-memory `CartNotifier` (`Map<productId, CartItem>`). Nothing is saved.
6. Checkout: the user enters an address, then either pays with Razorpay (on mobile), sees a simulated payment dialog (on web), or chooses COD. `OrderService.placeOrder` writes `orders/{id}` with copied unit prices and a total, all computed **on the client**.
7. Orders and service requests are read as streams filtered by `userId`. The admin screen reads all of them and updates `status` / `dealerStatus` directly from the widgets.

## Bugs

### Critical (security or money)

1. **Web checkout takes orders without real payment.** In `checkout_screen.dart:59`, every payment on web goes through `_simulatedPayment()`. The dialog accepts any card details and saves an order with `paymentMethod: 'razorpay_test_simulated'`. The web app is set up for Vercel (`web/vercel.json`), so anyone using a deployed web build can place "paid" orders without paying. Put the simulation behind a debug or test-mode flag, or block online payment on web.
2. **Users choose their own role.** `auth_service.dart:24-25` writes `role` and `dealerStatus` from the client. No Firestore rules are stored in this repo. Unless the rules on the server forbid it, a user can write `role: 'admin'` or `dealerStatus: 'approved'` to their own doc and get admin access or wholesale prices. **[fixed: `firestore.rules` is now in the repo and deployed. New profiles can only be `customer/none` or `dealer/pending`, users can't change their own `role` or `dealerStatus`, and only admins can. 39 emulator tests in `firebase-tests/`.]**
3. **Prices, totals and payment status come from the client.** `order_service.dart` writes `unitPrice`, `total` and `paymentId` exactly as the client computed them. The Razorpay payment signature is never checked on a server, so a changed client can save any total and any `paymentId`. This needs a Cloud Function that creates the Razorpay order and checks the signature, plus rules that block direct writes to `orders`. **[partly fixed: rules now require `userId`, `role` and `status: 'placed'` to match the signed-in user, and the `onOrderCreated` function re-prices every order from the catalogue and marks it `priceCheck: ok|mismatch` (shown to admins). Orders are still saved before the check, and the Razorpay signature is still not verified.]**
4. **The test Razorpay key is hard-coded** (`checkout_screen.dart:7`). That's fine for test mode, but it is a constant, so switching to live mode means editing code. Move it to `--dart-define`.

### High (wrong behaviour users will notice)

5. **The real admin screen was never shown** **[fixed]**. `/admin` opened a placeholder `AdminScreen` defined in `router.dart:56-87`, which only had a seed button. The full admin UI in `features/admin/admin_screen.dart` (orders, dealers, service desk) had the same class name and couldn't be reached.
6. **Endless splash screen if the profile doc is missing or fails to load.** In `router.dart:24-25`, a signed-in user with no `users/{uid}` doc stays on `/splash` forever. This happens if registration's second write fails, if an account was made in the console, or if the stream errors. The splash screen has no logout button and no error message, so the only way out is clearing app data.
7. **Registration is not all-or-nothing.** `auth_service.dart:17-29`: if `createUserWithEmailAndPassword` succeeds but the Firestore `set` fails, the Auth account exists with no profile, which causes the endless splash in #6. Retrying registration then fails with "email already in use".
8. **The cart carries over between accounts.** `cartProvider` doesn't depend on who is signed in. After logging out and in as someone else on the same device, the previous user's cart is still there, now priced for the new user's role. **[fixed: the cart resets when the signed-in user changes.]**
9. **Stock is ignored.** `Product.stock` is seeded but never checked or reduced. Products with `stock: 0` can still be added, and quantities have no upper limit. *(The new UI disables Add when `stock == 0` and shows stock on the detail page. Real enforcement needs a transaction when the order is placed.)* *(Dealer minimum order quantities are now enforced in the cart and re-checked on the server; stock is still not.)*
10. **Razorpay external wallets leave checkout stuck.** `checkout_screen.dart:24-26` doesn't handle `EVENT_EXTERNAL_WALLET`. If the user picks a wallet such as Paytm, neither the success nor the error handler runs, so `_busy` stays `true` and both pay buttons stay disabled. **[fixed: `EVENT_EXTERNAL_WALLET` is handled.]**
11. **A failed service booking locks the form** **[fixed]**. `service_screen.dart:33` calls `add()` with no try/catch. If it fails, `_busy` is never reset, the button stays disabled, and no error is shown.
12. **A stray button opened the service screen on top of itself** **[fixed]**. `service_screen.dart:107-112` had a leftover `IconButton` that pushed another `ServiceScreen`.
13. **Rejected dealers see "approval pending".** `router.dart:31` sends any unapproved dealer to `/pending`, and that page always says "Dealer approval pending", even after an admin has rejected them. **[fixed in UI: the pending screen now says the application was rejected.]**
14. **A broken product image breaks the card** **[fixed]**. `catalog_screen.dart:155` used `Image.network` without an `errorBuilder`.

### Medium

15. **Re-seeding overwrites live data.** `SeedService.seed()` uses `batch.set`, which replaces each product. Pressing "Seed" again resets every product's `stock` to 50 and undoes any price or `imageUrl` edits. The "run once" label is the only thing preventing this. **[fixed: seeding now only adds missing products and never changes existing ones.]**
16. **Raw Firebase errors are shown to users.** `login_screen.dart:37` displays `e.toString()`, for example `[firebase_auth/invalid-credential] The supplied auth credential is incorrect…`. **[fixed: the shared `errorMessage()` shows `FirebaseException.message` on every screen.]**
17. **Registration fields aren't checked.** An empty name or phone is accepted. The phone number is later used to prefill Razorpay and shown on the service desk. **[fixed: the client now requires name, phone and email.]**
18. **Admin status changes fail silently.** In `admin_screen.dart:90, 140, 215`, `update()` is fire-and-forget, so a permission error from Firestore rules disappears without any message. **[fixed: failures now show a message.]**
19. **An unknown status is shown as the default.** `admin_screen.dart:82, 207`: if an order's status isn't in the list, the dropdown shows `placed`/`open`, which hides the real value. Choosing "placed" then doesn't trigger an update. **[fixed: unknown statuses are shown as they are.]**
20. **Order lists can jump around.** The sort comparators in `providers.dart` replace a missing `createdAt` (a write still pending) with `DateTime.now()`, which is different on every comparison, so the order isn't stable while a write is pending.
21. **`myServiceProvider` isn't sorted**, unlike every other list, so "My requests" appears in arbitrary order.
22. **Order item maps are read without types.** In `orders_screen.dart:35` and `admin_screen.dart:101`, `it['unitPrice'] * it['qty']` on a `dynamic` map throws if either field is missing.
23. **`firebase_messaging` is a dependency but is never initialised or used.** **[fixed: `PushService` registers Android devices and Cloud Functions send order, service and dealer notifications.]**

## Code structure

1. **No data layer.** `providers.dart` calls `FirebaseFirestore.instance` and `FirebaseAuth.instance` directly, and the services create their own instances. Nothing can be replaced with a fake, which is why the only test never ran. Inject `FirebaseFirestore` / `FirebaseAuth` through providers, and give each collection one repository.
2. **Firestore writes are spread across screens.** `service_screen.dart` and `admin_screen.dart` write to Firestore directly, while orders and auth go through services. Use one approach.
3. **`providers.dart` does too many jobs.** It holds stream queries, the `CartItem` model, and the cart state notifier. `OrderService` imports `core/providers.dart` just to get `CartItem`, so a service depends on the UI state layer.
4. **Repeated logic:**
   - Cart total is computed in three places: `cart_screen`, `checkout_screen.build`, and `checkout_screen._total`. **[fixed: `cartTotalProvider`; `OrderService` still has its own copy]**
   - "Sort by `createdAt` descending" is copied three times.
   - Dates are formatted with `toString().substring(...)` four times. **[fixed: `formatDate` in `core/widgets.dart`]**
5. **Roles and statuses are plain strings** (`'admin'`, `'dealer'`, `'placed'`, `'open'`…) spread across the router, models, services and admin screen. A typo compiles fine and simply fails to match. Use enums.
6. **Two classes named `AdminScreen`** in different libraries, one of them inside `router.dart` **[fixed]**.
7. **The theme was hard-coded in each widget** (`Colors.blue.shade50`, `Color(0xFFE3F2FD)`…) instead of using `ThemeData` **[fixed: the colours are now in `core/theme.dart`]**.
8. **The test suite was the Flutter counter template** and didn't compile (`MyApp` doesn't exist) **[fixed: replaced with real tests]**.

## Found later (bulk orders, maps, notifications round)

24. **Long pill labels overflowed narrow rows** **[fixed]**. `Pill` used a `Row` with an unbounded `Text`, so labels like "Price check failed: verify before shipping" ran off-screen on phones. The label is now `Flexible` and wraps.
25. **The quantity dialog crashed when closing** **[fixed]**. Its `TextEditingController` was disposed as soon as the dialog's future completed, while the close animation was still building the `TextField`. The dialog now owns its controller in a `StatefulWidget`.
26. **Price checks compare against today's prices.** `onOrderCreated` re-prices from the current catalogue, so an admin changing a price in the seconds before an order is placed shows that order as a mismatch. That's a false alarm, which is why mismatches are flagged for review rather than cancelled.
27. **Web has no push notifications.** Web push needs a Firebase web app and a VAPID key, which don't exist yet (see README → Limitations).
28. **The lightbox squeezed the photo into a thin strip** **[fixed before release]**. The viewer's `Stack` sized itself to its top bar, so the zoomable image was about 50 px tall. It now uses `StackFit.expand`, and a test checks that the image area fills the screen.
29. **The login footer overflowed on narrow phones** **[fixed]**. "New to AquaNest? Create account" was a `Row`, which ran off-screen at large text sizes. It is now a `Wrap`.
30. **Referral codes for existing accounts.** Codes are assigned when a profile is created, so accounts made before the functions were deployed need `tools/backfill-referral-codes.mjs` run once.

