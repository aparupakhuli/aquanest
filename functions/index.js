// AquaNest Cloud Functions: order verification and notifications.
//
// Triggers
//   orders/{id}           created → re-check prices, notify customer + admins
//   orders/{id}           status  → notify customer (push, email, SMS for milestones)
//   serviceRequests/{id}  created → notify customer + admins
//   serviceRequests/{id}  status  → notify customer
//   users/{uid}           created → assign a referral code, apply the friend's code
//   users/{uid}           dealerStatus → tell the dealer they were approved/rejected
//   orders/{id}           delivered → first delivery of a referred user rewards the referrer
//
// Configuration (see functions/.env.example and README → Notifications):
//   secrets: EMAILJS_PRIVATE_KEY, TEXTBEE_API_KEY
//   params : EMAILJS_SERVICE_ID, EMAILJS_TEMPLATE_ID, EMAILJS_PUBLIC_KEY,
//            TEXTBEE_DEVICE_ID, ADMIN_EMAIL, ADMIN_PHONE
import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import * as logger from 'firebase-functions/logger';
import { defineSecret, defineString } from 'firebase-functions/params';
import { setGlobalOptions } from 'firebase-functions/v2';
import { onDocumentCreated, onDocumentUpdated } from 'firebase-functions/v2/firestore';
import { sendEmail, sendPush, sendSms } from './src/channels.js';
import * as msg from './src/messages.js';
import { parsePricing, verifyOrder } from './src/pricing.js';
import { couponProblem, generateCode, normalizeCode, parseReferralSettings } from './src/referral.js';

initializeApp();
setGlobalOptions({ region: 'asia-south1', maxInstances: 5 });

const EMAILJS_PRIVATE_KEY = defineSecret('EMAILJS_PRIVATE_KEY');
const TEXTBEE_API_KEY = defineSecret('TEXTBEE_API_KEY');
const EMAILJS_SERVICE_ID = defineString('EMAILJS_SERVICE_ID', { default: '' });
const EMAILJS_TEMPLATE_ID = defineString('EMAILJS_TEMPLATE_ID', { default: '' });
const EMAILJS_PUBLIC_KEY = defineString('EMAILJS_PUBLIC_KEY', { default: '' });
const TEXTBEE_DEVICE_ID = defineString('TEXTBEE_DEVICE_ID', { default: '' });
const ADMIN_EMAIL = defineString('ADMIN_EMAIL', { default: '' });
const ADMIN_PHONE = defineString('ADMIN_PHONE', { default: '' });

const secrets = [EMAILJS_PRIVATE_KEY, TEXTBEE_API_KEY];
const ALREADY_EXISTS = 6; // gRPC status code from Firestore create()
const db = () => getFirestore();

const emailCfg = () => ({
  serviceId: EMAILJS_SERVICE_ID.value(),
  templateId: EMAILJS_TEMPLATE_ID.value(),
  publicKey: EMAILJS_PUBLIC_KEY.value(),
  privateKey: EMAILJS_PRIVATE_KEY.value(),
});
const smsCfg = () => ({ apiKey: TEXTBEE_API_KEY.value(), deviceId: TEXTBEE_DEVICE_ID.value() });

const push = (uids, note, data) =>
  sendPush(db(), getMessaging(), FieldValue, uids, { title: note.title, body: note.body, data });
const email = (to, subject, message) => sendEmail(emailCfg(), { to, subject, message });
const sms = (to, message) => sendSms(smsCfg(), { to, message });

async function adminUids() {
  const snap = await db().collection('users').where('role', '==', 'admin').get();
  return snap.docs.map((d) => d.id);
}

async function profile(uid) {
  const snap = await db().doc(`users/${uid}`).get();
  return snap.exists ? snap.data() : null;
}

async function referralSettings() {
  return parseReferralSettings((await db().doc('settings/referral').get()).data());
}

/**
 * Redeems the order's coupon: in one transaction, reads it and marks it used
 * if it is valid for this order. Returns { percent, problem } for verifyOrder.
 */
async function redeemCoupon(orderRef, order) {
  const ref = db().doc(`users/${order.userId}/coupons/${order.couponId}`);
  return db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const coupon = snap.exists ? snap.data() : null;
    const problem = couponProblem(coupon, order, orderRef.id);
    if (!problem && coupon.status === 'available') {
      tx.update(ref, { status: 'used', usedOrderId: orderRef.id, usedAt: FieldValue.serverTimestamp() });
    }
    return { percent: Number(coupon?.percent) || 0, problem };
  });
}

/** Re-prices a new order from the catalogue and records the result on it. */
async function checkOrderPrices(ref, order, user) {
  const ids = [...new Set((order.items ?? []).map((i) => i.productId).filter(Boolean))];
  const [productSnaps, pricingSnap] = await Promise.all([
    ids.length ? db().getAll(...ids.map((id) => db().doc(`products/${id}`))) : [],
    db().doc('settings/dealerPricing').get(),
  ]);
  const products = Object.fromEntries(
    productSnaps.filter((s) => s.exists).map((s) => [s.id, s.data()]),
  );
  const coupon = order.couponId ? await redeemCoupon(ref, order) : null;
  const result = verifyOrder(order, user, products, parsePricing(pricingSnap.data()), coupon);
  await ref.update({
    priceCheck: result.ok ? 'ok' : 'mismatch',
    expectedTotal: result.expectedTotal,
    ...(result.ok ? {} : { priceProblems: result.problems.slice(0, 10) }),
  });
  if (!result.ok) logger.warn('Order failed price check', { orderId: ref.id, problems: result.problems });
  return result;
}

export const onOrderCreated = onDocumentCreated({ document: 'orders/{orderId}', secrets }, async (event) => {
  const snap = event.data;
  if (!snap) return;
  const order = snap.data();
  const user = await profile(order.userId);
  const check = await checkOrderPrices(snap.ref, order, user);

  const m = msg.orderPlaced(snap.id, order);
  const flag = check.ok ? '' : ' ⚠ price check failed';
  const data = { type: 'order', orderId: snap.id };
  await Promise.all([
    push([order.userId], m.customer, data),
    email(order.userEmail, m.customer.subject, m.customer.email),
    sms(order.userPhone || user?.phone, m.customer.sms),
    push(await adminUids(), { title: m.admin.title + flag, body: m.admin.body }, data),
    email(ADMIN_EMAIL.value(), m.admin.subject + flag, m.admin.email +
      (check.ok ? '' : `\n\nPRICE CHECK FAILED:\n- ${check.problems.join('\n- ')}`)),
  ]);
});

export const onOrderUpdated = onDocumentUpdated({ document: 'orders/{orderId}', secrets }, async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!before || !after || before.status === after.status) return; // ignore priceCheck writes etc.
  const m = msg.orderStatusChanged(event.params.orderId, after);
  await Promise.all([
    push([after.userId], m, { type: 'order', orderId: event.params.orderId }),
    email(after.userEmail, m.subject, m.email),
    m.sendSms ? sms(after.userPhone, m.sms) : null,
    after.status === 'delivered' ? rewardReferrer(after.userId, event.params.orderId) : null,
  ]);
});

/**
 * On a referred user's first delivered order, give their referrer a one-time
 * coupon. The buyer is marked referralRewarded in the same transaction, so a
 * second delivery (or a retried trigger) never pays out twice.
 */
async function rewardReferrer(buyerUid, orderId) {
  const buyerRef = db().doc(`users/${buyerUid}`);
  const { referrerPercent } = await referralSettings();
  const reward = await db().runTransaction(async (tx) => {
    const buyer = (await tx.get(buyerRef)).data();
    if (!buyer?.referredBy || buyer.referralRewarded) return null;
    tx.update(buyerRef, { referralRewarded: true });
    if (referrerPercent <= 0) return null;
    tx.create(db().collection(`users/${buyer.referredBy}/coupons`).doc(), {
      percent: referrerPercent,
      reason: 'referral',
      status: 'available',
      fromUser: buyerUid,
      orderId,
      createdAt: FieldValue.serverTimestamp(),
    });
    return { referrer: buyer.referredBy, friend: buyer.name };
  });
  if (reward) {
    await push([reward.referrer], msg.referralRewarded(reward.friend, referrerPercent), { type: 'referral' });
  }
}

/** Reserves a unique referral code for [uid] in referralCodes/{code}. */
async function assignReferralCode(uid) {
  for (let attempt = 0; attempt < 5; attempt++) {
    const code = generateCode();
    try {
      await db().doc(`referralCodes/${code}`).create({ uid, createdAt: FieldValue.serverTimestamp() });
      return code;
    } catch (e) {
      if (e.code !== ALREADY_EXISTS) throw e;
    }
  }
  throw new Error('Could not find a free referral code');
}

export const onUserCreated = onDocumentCreated('users/{uid}', async (event) => {
  const uid = event.params.uid;
  // Re-read: events can be delivered twice, and the first run may have
  // already assigned a code.
  const fresh = await event.data?.ref.get();
  const user = fresh?.data();
  if (!user || user.referralCode) return;
  const update = { referralCode: await assignReferralCode(uid) };

  const friendCode = normalizeCode(user.referredByCode);
  if (friendCode) {
    const codeSnap = await db().doc(`referralCodes/${friendCode}`).get();
    const referrer = codeSnap.get('uid');
    if (referrer && referrer !== uid) {
      update.referredBy = referrer;
      const { refereePercent } = await referralSettings();
      if (refereePercent > 0) {
        // Fixed id: a duplicate run can't issue a second welcome coupon.
        await db()
          .doc(`users/${uid}/coupons/welcome`)
          .create({
            percent: refereePercent,
            reason: 'welcome',
            status: 'available',
            createdAt: FieldValue.serverTimestamp(),
          })
          .catch((e) => {
            if (e.code !== ALREADY_EXISTS) throw e;
          });
      }
    } else {
      update.referralCodeInvalid = true;
      logger.info('Unknown or own referral code at sign-up', { uid });
    }
  }
  await event.data.ref.update(update);
});

export const onServiceRequestCreated = onDocumentCreated(
  { document: 'serviceRequests/{requestId}', secrets },
  async (event) => {
    const request = event.data?.data();
    if (!request) return;
    const m = msg.serviceBooked(request);
    const data = { type: 'service', requestId: event.params.requestId };
    await Promise.all([
      push([request.userId], m.customer, data),
      sms(request.phone, m.customer.sms),
      push(await adminUids(), m.admin, data),
      email(ADMIN_EMAIL.value(), m.admin.subject, m.admin.email),
      sms(ADMIN_PHONE.value(), `AquaNest: ${m.admin.title} from ${request.userName}`),
    ]);
  },
);

export const onServiceRequestUpdated = onDocumentUpdated(
  { document: 'serviceRequests/{requestId}', secrets },
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after || before.status === after.status) return;
    const m = msg.serviceStatusChanged(after);
    await Promise.all([
      push([after.userId], m, { type: 'service', requestId: event.params.requestId }),
      sms(after.phone, m.sms),
    ]);
  },
);

export const onDealerStatusChanged = onDocumentUpdated({ document: 'users/{uid}', secrets }, async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!before || !after || after.role !== 'dealer') return;
  if (before.dealerStatus === after.dealerStatus) return; // e.g. fcmTokens changes
  if (!['approved', 'rejected'].includes(after.dealerStatus)) return;
  const m = msg.dealerStatusChanged(after);
  await Promise.all([
    push([event.params.uid], m, { type: 'dealer' }),
    email(after.email, m.subject, `Hi ${after.name || 'there'},\n\n${m.body}\n\nAquaNest`),
  ]);
});
