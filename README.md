# AquaNest: Water Purifier Store

Flutter + Firebase e-commerce app for water purifiers, dispensers, pumps, filters and spares, with Customer, Dealer and Admin roles and an n8n workflow that posts to Instagram daily.

**Live admin panel:** <your-vercel-url>
**Demo video:** <link>

## Screenshots
| Catalog | Cart | Admin |
|---|---|---|
| ![Catalog](docs/screenshots/catalog.png) | ![Cart](docs/screenshots/cart.png) | ![Admin](docs/screenshots/admin.png) |

## Features
**Customer:** 52-product catalog, search and category filter, cart, checkout, order history, service booking.
**Dealer:** separate registration with admin approval, wholesale prices (20% below retail), bulk orders.
**Admin (Flutter Web on Vercel):** live orders with status updates, dealer approve/reject, service desk.
**AI automation:** scheduled n8n workflow that picks a product, generates a caption with hashtags and an image, hosts the image and posts it to Instagram via the Meta Graph API.

## Tech stack
Flutter, Riverpod, go_router, Firebase Auth, Firestore, FCM, Cloudinary, n8n (Docker), Vercel.

## Project structure
```
lib/
  core/       router, providers
  models/     app_user, product, app_order, service_request
  services/   auth, order, seed
  features/   auth, customer, admin
```
The router reads `users/{uid}.role` and redirects to the customer, dealer, pending-approval or admin screen. Order prices are snapshotted at purchase time.

## Firestore data model
- `users/{uid}`: name, email, phone, role, dealerStatus
- `products/{id}`: name, category, imageUrl, retailPrice, wholesalePrice, stock
- `orders/{id}`: userId, items[], total, status, paymentMethod, address, createdAt
- `serviceRequests/{id}`: userId, type, description, preferredDate, status

Rules are in [`firestore.rules`](firestore.rules). Users cannot change their own role.

## Getting started
```bash
git clone https://github.com/aparupakhuli/aquanest-water-store.git
cd aquanest-water-store
flutter pub get
flutterfire configure     # connect your own Firebase project
flutter run
```
1. In Firebase, enable Email/Password auth and Firestore, then publish `firestore.rules`.
2. **Create an admin:** register normally, then set `role` to `admin` on that user's document in the Firestore console.
3. **Seed products:** run the seed once as admin (`lib/services/seed_service.dart`).

### Admin panel (web)
```bash
flutter build web --release
cd build/web && vercel --prod
```

### Instagram automation
Import `n8n/instagram-workflow.json` into n8n, add your own credentials (see `.env.example`) and activate the schedule trigger.

## Test accounts
| Role | Email | Password |
|---|---|---|
| Customer | | |
| Dealer | | |
| Admin | | |

## Free-tier alternatives and limitations
- **Payments:** Razorpay test mode required KYC on my account, so checkout currently supports Cash on Delivery.
- **Images:** Firebase Storage is not free, so product images are hosted on Cloudinary.
- **Not yet implemented:** list anything unfinished here, honestly.

## License
MIT. See [LICENSE](LICENSE).
