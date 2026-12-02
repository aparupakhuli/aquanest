// End-to-end check of the Firestore triggers against the local emulators.
// First create two throwaway files (git-ignored) so the emulator has empty
// channel settings: functions/.env.local with the keys from .env.example left
// empty, and functions/.secret.local with EMAILJS_PRIVATE_KEY=x and TEXTBEE_API_KEY=x.
// Run from the repo root:
//   firebase emulators:exec --only functions,firestore --project demo-aquanest "node functions/integration/triggers.int.js"
import assert from 'node:assert/strict';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

initializeApp({ projectId: 'demo-aquanest' });
const db = getFirestore();

async function waitFor(ref, predicate, label, ms = 30000) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    const snap = await ref.get();
    if (snap.exists && predicate(snap.data())) return snap.data();
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`Timed out waiting for ${label}`);
}

await Promise.all([
  db.doc('users/dealer').set({ name: 'Dev', email: 'dev@test.dev', phone: '9000000002', role: 'dealer', dealerStatus: 'approved' }),
  db.doc('users/cust').set({ name: 'Cara', email: 'cara@test.dev', phone: '9000000001', role: 'customer', dealerStatus: 'none' }),
  db.doc('products/a').set({ name: 'RO', retailPrice: 1000, wholesalePrice: 800, stock: 50 }),
  db.doc('settings/dealerPricing').set({ minOrderQty: 5, tiers: [{ minQty: 10, discountPercent: 5 }] }),
]);

const base = { status: 'placed', paymentMethod: 'cod', address: 'Kolkata 700001', createdAt: new Date() };

// 1. Honest dealer order → priceCheck ok
const good = await db.collection('orders').add({
  ...base, userId: 'dealer', userName: 'Dev', userEmail: 'dev@test.dev', role: 'dealer',
  items: [{ productId: 'a', name: 'RO', qty: 10, unitPrice: 760 }], total: 7600,
});
const g = await waitFor(good, (d) => d.priceCheck, 'priceCheck on honest order');
assert.equal(g.priceCheck, 'ok');
assert.equal(g.expectedTotal, 7600);
console.log('✔ honest dealer order passes the price check');

// 2. Customer sending dealer prices → mismatch with reasons
const bad = await db.collection('orders').add({
  ...base, userId: 'cust', userName: 'Cara', userEmail: 'cara@test.dev', role: 'customer',
  items: [{ productId: 'a', name: 'RO', qty: 1, unitPrice: 1 }], total: 1,
});
const b = await waitFor(bad, (d) => d.priceCheck, 'priceCheck on tampered order');
assert.equal(b.priceCheck, 'mismatch');
assert.equal(b.expectedTotal, 1000);
assert.ok(b.priceProblems.some((p) => p.includes('expected 1000')));
console.log('✔ tampered customer order is flagged:', b.priceProblems.join('; '));

// 3. Status change and dealer approval run without errors (channels unconfigured → skipped)
await good.update({ status: 'shipped' });
await db.collection('serviceRequests').add({ userId: 'cust', userName: 'Cara', phone: '9000000001', type: 'Repair', description: 'Leak', status: 'open', createdAt: new Date() });
await db.doc('users/dealer').update({ dealerStatus: 'rejected' });
await new Promise((r) => setTimeout(r, 4000));
const after = (await good.get()).data();
assert.equal(after.status, 'shipped');
assert.equal(after.priceCheck, 'ok'); // update trigger did not re-run the check
console.log('✔ status/service/dealer triggers ran');
process.exit(0);
