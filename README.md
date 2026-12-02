# AquaNest

AquaNest is a store app for water purifiers, dispensers, pumps, filters and spare parts, built with Flutter and Firebase. One app serves three kinds of user:

- **Customers** browse the catalogue, pay online (Razorpay) or cash on delivery, track orders and book service visits.
- **Dealers** sign up, wait for admin approval, then order at wholesale prices with bulk discounts.
- **Admins** manage orders, approve dealers, run the service desk and set dealer pricing terms.

| | |
|---|---|
| **Live web app** | _TODO: Vercel URL_ |
| **Demo video** | _TODO: link_ |
| **Android APK** | _TODO: link to release_ |

## Test accounts

Created with `tools/create-test-accounts.mjs`. Passwords are generated on each run and are **not** stored in this repo; ask the maintainer.

| Role | Email | What to try |
|---|---|---|
| Admin | _TODO_ | Orders tab (price-check flags), approve dealers, Dealer pricing, service desk |
| Dealer (approved) | _TODO_ | Wholesale prices, minimum quantities, bulk discounts, reorder |
| Customer | _TODO_ | Shop, checkout (COD or Razorpay test card), map address, book a service |

Razorpay is in **test mode**. Use card `4111 1111 1111 1111`, any future expiry and any CVV.

## Features

- **Catalogue:** search, category filters, product detail and stock status. Product images are generated and hosted on Cloudinary.
- **Pricing by role:** retail for customers and wholesale for approved dealers. Admins can add a minimum order quantity and tiered bulk discounts (for example 10+ units −5%) under **Admin → menu → Dealer pricing**.
- **Bulk ordering for dealers:** ±10 steps, typing an exact quantity, "add N more for X% off" hints, and one-tap **Reorder** of past orders.
- **Checkout:** Razorpay on Android and iOS, cash on delivery, and a delivery pin on an OpenStreetMap map (search, tap, or use my location). Admins can open the pin from the order.
- **Referrals:** every user gets a code to share from the account sheet (tap your avatar). A friend who signs up with it gets a welcome discount, and the referrer gets a one-time discount when that friend's first order is delivered. Admins set both percentages under **Admin → menu → Referral rewards**; they are off (0%) until set. Rewards are issued and redeemed only by Cloud Functions.
- **Look and feel:** light and dark mode (System / Light / Dark in the account sheet or admin menu), a full-screen zoomable product photo viewer, and subtle motion (grid fade-in, tab cross-fade, animated cart badge and quantities). Motion turns off when the OS "remove animations" setting is on.
- **Orders and service:** order history with status, service booking (installation, repair, filter change and so on), and admin status updates.
- **Notifications** (Cloud Functions):
  - Push (FCM, Android) for order, service and dealer-approval updates.
  - Email (EmailJS) and SMS (TextBee) to the customer and the admin.
- **Server-side checks:**
  - Firestore security rules decide who can read and write what.
  - Every new order is re-priced on the server and flagged if it doesn't match the catalogue.

## Tech

Flutter 3.41 · Riverpod 3 · go_router · Firebase Auth / Firestore / Cloud Messaging / Cloud Functions (Node 22) · Razorpay · flutter_map + OpenStreetMap / Nominatim · Cloudinary · Hugging Face · EmailJS · TextBee · Vercel (web)

```
lib/
  core/       providers (all Riverpod state), router (role-based redirects), theme, shared widgets
  features/   auth, customer (shop, cart, checkout, orders, service, map), admin
  models/     Product, AppUser, AppOrder, DealerPricing / LinePrice
  services/   auth, orders, seeding, geocoding, push
functions/    Cloud Functions: order price check + notifications
firestore.rules, firebase-tests/   security rules and their emulator tests
tools/        admin scripts: test accounts, product image backfill
automation/   n8n workflow that posts products to Instagram and WhatsApp Status
docs/         code review, demo script
```

## Run it locally

```bash
flutter pub get
flutter run                      # Android / iOS device or emulator
flutter test                     # app tests, no Firebase needed
flutter analyze

cd firebase-tests && npm install && npm run test:emulator   # security rules
cd functions && npm install && npm test                     # functions logic
```

## Deploy

```bash
firebase deploy --only firestore:rules
firebase deploy --only functions          # needs the Blaze plan; see Notifications
flutter build web --release               # then deploy build/web to Vercel
```

After the first Vercel deploy, add the Vercel domain under **Firebase console → Authentication → Settings → Authorized domains**.

### Notifications setup

1. Copy `functions/.env.example` to `functions/.env` and fill in the EmailJS IDs, the TextBee device ID and the admin email and phone. Leave a channel empty to turn it off.
2. Store the two secret keys in Secret Manager:
   ```bash
   firebase functions:secrets:set EMAILJS_PRIVATE_KEY
   firebase functions:secrets:set TEXTBEE_API_KEY
   ```
3. In EmailJS:
   - Turn on **Account → Security → Allow API for non-browser applications**.
   - Create one template with **To** set to `{{to_email}}`, **Subject** set to `{{subject}}`, and body `{{message}}`.
4. `firebase deploy --only functions`

### Product images

```bash
cd tools && npm install
cp .env.example .env              # service account path, HF token, Cloudinary keys
npm run images -- --dry-run       # see what would be generated
npm run images -- --limit 3       # try a few
npm run images                    # all products without an image
```

## Limitations

- **Generated product images are illustrations**, not photos of the real products.
- **Referrals need the Cloud Functions deployed.** Until they are, new users get no code and coupons aren't issued. After deploying, run `cd tools && npm run referral-codes` once to give existing users a code.
- **WhatsApp Status uses WAHA, an unofficial WhatsApp Web API.** The number can be banned; use a spare one.
- **Web checkout simulates payment.** The Razorpay plugin doesn't support web, so the web build shows a test payment dialog. Use the Android app for real test-mode payments. Don't take real orders through the web build.
- **The Razorpay payment signature isn't verified on a server.** Orders are re-priced and flagged on the server, but a payment ID is not proven to be real.
- **Stock isn't reserved or reduced** when an order is placed.
- **Push notifications are Android only.** Web needs a Firebase web app with a VAPID key, and iOS needs an APNs key.
- **Prices are checked against the current catalogue.** An order placed seconds after a price change can be flagged by mistake.
- **SMS goes through TextBee,** which sends from a real Android phone. It's fine for a demo but not for volume.
- **Order lists are sorted on the client** to avoid composite indexes. That's fine at demo scale.

See [`docs/code-review.md`](docs/code-review.md) for the full list of known issues.
