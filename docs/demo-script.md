# Demo recording script (≈6–8 minutes)

Record the phone with `scrcpy --record demo.mp4` (Android) or the emulator's screen recorder, and the browser with OBS or any screen recorder. Use the three test accounts from the README.

**Before recording**
- Product images are filled in (`tools` → `npm run images`).
- Dealer pricing is set: for example minimum 5, 10+ −5%, 25+ −8%.
- Notifications are deployed, and the phone has notifications allowed.
- Firebase console is open in a browser tab on Firestore → `orders`.

## 1. Customer (2 min)
1. The launcher icon and the **AquaNest** name on the home screen.
2. Log in as the customer. Show the greeting, search ("RO"), and category chips.
3. Open a product: description, stock, retail price. Add it to the cart.
4. Go to the cart, then checkout. Tap **Pick on map**, search an address, then **Use this location**.
5. Pay with Razorpay test card `4111 1111 1111 1111`, or choose COD.
6. Show the order confirmation and the push notification arriving. If email and SMS are set up, show the email inbox too.
7. Service tab: book a filter change.

## 2. Dealer (1.5 min)
1. Log in as the dealer. Prices are now wholesale.
2. Add a product: it starts at the minimum (5). Show the dealer terms banner.
3. Tap **+10** to reach the tier: the "5% bulk off" price and the "Add N more for 8% off" hint.
4. Tap the quantity and type 25 to see the 8% tier.
5. Place the order. Then go to Orders, open a past order, and tap **Reorder**.

## 3. Admin (2 min)
1. Log in as the admin.
2. Orders: open the new orders, show the bulk discount labels, **Open in map**, and change a status to *shipped*. The customer's phone gets the push.
3. Dealers: approve or reject a pending dealer.
4. Service desk: set the filter-change request to *scheduled*.
5. Menu → **Dealer pricing**: show or edit the minimum and tiers.

## 4. Firebase (1.5 min)
1. Firestore → `orders/{id}`: copied unit prices, `discountPercent`, `location` GeoPoint, and `priceCheck: "ok"` with `expectedTotal`, both written by the Cloud Function.
2. Firestore → Rules tab: the deployed rules. Briefly show that roles can't be self-assigned.
3. Functions → Logs: `onOrderCreated` and `onOrderUpdated` runs.
4. Authentication: the three test users.
5. Optional: the Cloudinary media library `aquanest/products`, and the n8n workflow canvas.

## Closing (15 s)
Show the README limitations section, or say them: web uses simulated payments, push is Android only, and the product images are generated.
