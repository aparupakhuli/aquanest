// Firestore rules tests. Run with: npm run test:emulator (from firebase-tests/).
// They mirror the reads and writes the Flutter app actually makes.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  addDoc, collection, deleteDoc, doc, getDoc, getDocs, query, serverTimestamp,
  setDoc, updateDoc, where,
} from 'firebase/firestore';

let env;
const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

const customerProfile = {
  name: 'Cara', email: 'cara@test.dev', phone: '9000000001',
  role: 'customer', dealerStatus: 'none', createdAt: serverTimestamp(),
};
const order = (uid, extra = {}) => ({
  userId: uid, userName: 'x', userEmail: 'x@test.dev', role: 'customer',
  items: [{ productId: 'p1', name: 'P1', qty: 1, unitPrice: 100 }],
  total: 100, status: 'placed', paymentMethod: 'cod', paymentId: '', address: 'Somewhere 123',
  createdAt: serverTimestamp(), ...extra,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-aquanest',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const f = ctx.firestore();
    await setDoc(doc(f, 'users/admin'), { name: 'Ada', role: 'admin', dealerStatus: 'none' });
    await setDoc(doc(f, 'users/cust'), { name: 'Cara', role: 'customer', dealerStatus: 'none' });
    await setDoc(doc(f, 'users/dealer'), { name: 'Dev', role: 'dealer', dealerStatus: 'approved' });
    await setDoc(doc(f, 'users/pending'), { name: 'Pat', role: 'dealer', dealerStatus: 'pending' });
    await setDoc(doc(f, 'products/p1'), { name: 'P1', retailPrice: 100, wholesalePrice: 80 });
    await setDoc(doc(f, 'settings/dealerPricing'), { minOrderQty: 1, tiers: [] });
    await setDoc(doc(f, 'orders/o-cust'), order('cust'));
    await setDoc(doc(f, 'orders/o-dealer'), order('dealer', { role: 'dealer' }));
    await setDoc(doc(f, 'serviceRequests/s-cust'), { userId: 'cust', status: 'open', type: 'Repair' });
    await setDoc(doc(f, 'users/cust/coupons/c1'), { percent: 10, reason: 'welcome', status: 'available' });
    await setDoc(doc(f, 'users/cust/coupons/used'), { percent: 10, reason: 'welcome', status: 'used' });
    await setDoc(doc(f, 'users/dealer/coupons/d1'), { percent: 10, reason: 'referral', status: 'available' });
    await setDoc(doc(f, 'referralCodes/CARA123'), { uid: 'cust' });
    await setDoc(doc(f, 'settings/referral'), { refereePercent: 10, referrerPercent: 5 });
  });
});

describe('sign-up (users/{uid} create)', () => {
  test('customer can create own profile', () =>
    assertSucceeds(setDoc(doc(db('new1'), 'users/new1'), customerProfile)));
  test('dealer can register as pending', () =>
    assertSucceeds(setDoc(doc(db('new1'), 'users/new1'),
      { ...customerProfile, role: 'dealer', dealerStatus: 'pending' })));
  test('cannot register as admin', () =>
    assertFails(setDoc(doc(db('new1'), 'users/new1'), { ...customerProfile, role: 'admin' })));
  test('cannot self-approve as dealer', () =>
    assertFails(setDoc(doc(db('new1'), 'users/new1'),
      { ...customerProfile, role: 'dealer', dealerStatus: 'approved' })));
  test("cannot create someone else's profile", () =>
    assertFails(setDoc(doc(db('new1'), 'users/other'), customerProfile)));
  test('cannot add unexpected fields', () =>
    assertFails(setDoc(doc(db('new1'), 'users/new1'), { ...customerProfile, isAdmin: true })));
});

describe('profiles', () => {
  test('user reads own profile', () => assertSucceeds(getDoc(doc(db('cust'), 'users/cust'))));
  test("user cannot read another user's profile", () =>
    assertFails(getDoc(doc(db('cust'), 'users/dealer'))));
  test('user can update phone and fcmTokens', () =>
    assertSucceeds(updateDoc(doc(db('cust'), 'users/cust'), { phone: '9111111111', fcmTokens: ['t1'] })));
  test('user cannot promote themselves', () =>
    assertFails(updateDoc(doc(db('cust'), 'users/cust'), { role: 'admin' })));
  test('pending dealer cannot approve themselves', () =>
    assertFails(updateDoc(doc(db('pending'), 'users/pending'), { dealerStatus: 'approved' })));
  test('admin lists dealers (Dealers tab query)', () =>
    assertSucceeds(getDocs(query(collection(db('admin'), 'users'), where('role', '==', 'dealer')))));
  test('non-admin cannot list dealers', () =>
    assertFails(getDocs(query(collection(db('cust'), 'users'), where('role', '==', 'dealer')))));
  test('admin approves a dealer', () =>
    assertSucceeds(updateDoc(doc(db('admin'), 'users/pending'), { dealerStatus: 'approved' })));
});

describe('catalogue and settings', () => {
  test('signed-in user reads products', () =>
    assertSucceeds(getDocs(collection(db('cust'), 'products'))));
  test('signed-out visitor cannot read products', () =>
    assertFails(getDocs(collection(db(null), 'products'))));
  test('customer cannot edit products', () =>
    assertFails(updateDoc(doc(db('cust'), 'products/p1'), { retailPrice: 1 })));
  test('admin seeds products', () =>
    assertSucceeds(setDoc(doc(db('admin'), 'products/p2'), { name: 'P2', retailPrice: 5 })));
  test('dealer reads dealer pricing', () =>
    assertSucceeds(getDoc(doc(db('dealer'), 'settings/dealerPricing'))));
  test('dealer cannot change dealer pricing', () =>
    assertFails(setDoc(doc(db('dealer'), 'settings/dealerPricing'), { minOrderQty: 0, tiers: [] })));
  test('admin changes dealer pricing', () =>
    assertSucceeds(setDoc(doc(db('admin'), 'settings/dealerPricing'), { minOrderQty: 5, tiers: [] })));
});

describe('orders', () => {
  test('customer places own order', () =>
    assertSucceeds(addDoc(collection(db('cust'), 'orders'), order('cust'))));
  test('approved dealer places dealer order', () =>
    assertSucceeds(addDoc(collection(db('dealer'), 'orders'), order('dealer', { role: 'dealer' }))));
  test('customer cannot claim the dealer role on an order', () =>
    assertFails(addDoc(collection(db('cust'), 'orders'), order('cust', { role: 'dealer' }))));
  test('cannot place an order for someone else', () =>
    assertFails(addDoc(collection(db('cust'), 'orders'), order('dealer'))));
  test('cannot create an order already marked delivered', () =>
    assertFails(addDoc(collection(db('cust'), 'orders'), order('cust', { status: 'delivered' }))));
  test('cannot create a zero-total order', () =>
    assertFails(addDoc(collection(db('cust'), 'orders'), order('cust', { total: 0 }))));
  test('customer lists own orders (My orders query)', () =>
    assertSucceeds(getDocs(query(collection(db('cust'), 'orders'), where('userId', '==', 'cust')))));
  test("customer cannot read another user's order", () =>
    assertFails(getDoc(doc(db('cust'), 'orders/o-dealer'))));
  test('customer cannot list all orders', () =>
    assertFails(getDocs(collection(db('cust'), 'orders'))));
  test('customer cannot change order status', () =>
    assertFails(updateDoc(doc(db('cust'), 'orders/o-cust'), { status: 'delivered' })));
  test('admin lists all orders and updates status', async () => {
    await assertSucceeds(getDocs(collection(db('admin'), 'orders')));
    await assertSucceeds(updateDoc(doc(db('admin'), 'orders/o-cust'), { status: 'shipped' }));
  });
  test('admin cannot rewrite order totals', () =>
    assertFails(updateDoc(doc(db('admin'), 'orders/o-cust'), { total: 1 })));
  test('nobody deletes orders', () => assertFails(deleteDoc(doc(db('admin'), 'orders/o-cust'))));
});

describe('service requests', () => {
  test('customer books a service', () =>
    assertSucceeds(addDoc(collection(db('cust'), 'serviceRequests'),
      { userId: 'cust', status: 'open', type: 'Repair', createdAt: serverTimestamp() })));
  test('cannot book as completed', () =>
    assertFails(addDoc(collection(db('cust'), 'serviceRequests'),
      { userId: 'cust', status: 'completed', type: 'Repair' })));
  test('customer lists own requests', () =>
    assertSucceeds(getDocs(query(collection(db('cust'), 'serviceRequests'), where('userId', '==', 'cust')))));
  test("dealer cannot read customer's request", () =>
    assertFails(getDoc(doc(db('dealer'), 'serviceRequests/s-cust'))));
  test('admin updates status', () =>
    assertSucceeds(updateDoc(doc(db('admin'), 'serviceRequests/s-cust'), { status: 'scheduled' })));
});

describe('referrals', () => {
  test('sign-up may include a referral code', () =>
    assertSucceeds(setDoc(doc(db('newbie'), 'users/newbie'), { ...customerProfile, referredByCode: 'CARA123' })));
  test('referral code must look like a code', () =>
    assertFails(setDoc(doc(db('newbie'), 'users/newbie'), { ...customerProfile, referredByCode: 'x; drop' })));
  test('users cannot give themselves a referral code', () =>
    assertFails(updateDoc(doc(db('cust'), 'users/cust'), { referralCode: 'MINE' })));
  test('users cannot set who referred them after sign-up', () =>
    assertFails(updateDoc(doc(db('cust'), 'users/cust'), { referredBy: 'dealer' })));
  test('user reads own coupons (checkout query)', () =>
    assertSucceeds(getDocs(query(collection(db('cust'), 'users/cust/coupons'), where('status', '==', 'available')))));
  test("user cannot read someone else's coupons", () =>
    assertFails(getDocs(collection(db('dealer'), 'users/cust/coupons'))));
  test('user cannot mint a coupon', () =>
    assertFails(setDoc(doc(db('cust'), 'users/cust/coupons/free'), { percent: 90, status: 'available' })));
  test('user cannot un-use a coupon', () =>
    assertFails(updateDoc(doc(db('cust'), 'users/cust/coupons/used'), { status: 'available' })));
  test('nobody reads the referral code table from the app', () =>
    assertFails(getDoc(doc(db('cust'), 'referralCodes/CARA123'))));
  test('signed-in user reads referral settings', () =>
    assertSucceeds(getDoc(doc(db('cust'), 'settings/referral'))));
  test('customer cannot change referral settings', () =>
    assertFails(setDoc(doc(db('cust'), 'settings/referral'), { refereePercent: 90 })));
  test('order with own available coupon is allowed', () =>
    assertSucceeds(addDoc(collection(db('cust'), 'orders'),
      order('cust', { subtotal: 100, couponId: 'c1', couponPercent: 10, discount: 10, total: 90 }))));
  test('order with a used coupon is rejected', () =>
    assertFails(addDoc(collection(db('cust'), 'orders'),
      order('cust', { couponId: 'used', couponPercent: 10, discount: 10, total: 90 }))));
  test("order with someone else's coupon is rejected", () =>
    assertFails(addDoc(collection(db('cust'), 'orders'),
      order('cust', { couponId: 'd1', couponPercent: 10, discount: 10, total: 90 }))));
  test('order with a made-up coupon is rejected', () =>
    assertFails(addDoc(collection(db('cust'), 'orders'),
      order('cust', { couponId: 'nope', couponPercent: 50, discount: 50, total: 50 }))));
});
