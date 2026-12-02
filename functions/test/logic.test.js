import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { sendEmail, sendPush, sendSms } from '../src/channels.js';
import * as msg from '../src/messages.js';
import { discountFor, linePrice, parsePricing, verifyOrder } from '../src/pricing.js';

// Same terms and cases as test/unit/dealer_pricing_test.dart in the app.
const terms = parsePricing({
  minOrderQty: 5,
  tiers: [
    { minQty: 50, discountPercent: 12.5 },
    { minQty: 10, discountPercent: 5 },
    { minQty: 25, discountPercent: 8 },
  ],
});
const dealer = { role: 'dealer', dealerStatus: 'approved' };
const pending = { role: 'dealer', dealerStatus: 'pending' };
const customer = { role: 'customer', dealerStatus: 'none' };
const product = { retailPrice: 1000, wholesalePrice: 800 };

describe('pricing (mirrors the Dart rules)', () => {
  test('parsePricing sorts tiers, drops invalid ones, clamps minimum', () => {
    const p = parsePricing({
      minOrderQty: 0,
      tiers: [{ minQty: 25, discountPercent: 8 }, { minQty: 0, discountPercent: 3 }, { minQty: 5, discountPercent: 0 }, 'x'],
    });
    assert.equal(p.minOrderQty, 1);
    assert.deepEqual(p.tiers, [{ minQty: 25, discountPercent: 8 }]);
    assert.deepEqual(parsePricing(undefined), { minOrderQty: 1, tiers: [] });
  });

  test('discountFor picks the highest tier reached', () => {
    assert.deepEqual([1, 9, 10, 24, 25, 500].map((q) => discountFor(terms, q)), [0, 0, 5, 5, 8, 12.5]);
  });

  test('linePrice: customers and pending dealers pay retail', () => {
    assert.deepEqual(linePrice(product, customer, 60, terms), { unitPrice: 1000, belowMinimum: false });
    assert.deepEqual(linePrice(product, pending, 1, terms), { unitPrice: 1000, belowMinimum: false });
  });

  test('linePrice: approved dealers get wholesale, tiers and the minimum', () => {
    assert.deepEqual(linePrice(product, dealer, 3, terms), { unitPrice: 800, belowMinimum: true });
    assert.equal(linePrice(product, dealer, 25, terms).unitPrice, 736);
    assert.equal(linePrice({ retailPrice: 999, wholesalePrice: 799 }, dealer, 50, terms).unitPrice, 699);
  });
});

describe('verifyOrder', () => {
  const products = { a: product, b: { retailPrice: 100, wholesalePrice: 80 } };
  const dealerOrder = {
    role: 'dealer',
    items: [{ productId: 'a', qty: 25, unitPrice: 736 }, { productId: 'b', qty: 5, unitPrice: 80 }],
    total: 736 * 25 + 80 * 5,
  };

  test('accepts an order priced exactly like the app', () => {
    const r = verifyOrder(dealerOrder, dealer, products, terms);
    assert.deepEqual(r, { ok: true, expectedTotal: 18800, problems: [] });
  });

  test('flags tampered unit prices and totals', () => {
    const r = verifyOrder({ ...dealerOrder, items: [{ productId: 'a', qty: 25, unitPrice: 1 }], total: 25 }, dealer, products, terms);
    assert.equal(r.ok, false);
    assert.equal(r.expectedTotal, 736 * 25);
    assert.match(r.problems.join('|'), /priced 1, expected 736/);
  });

  test('flags a customer claiming dealer prices', () => {
    const r = verifyOrder({ ...dealerOrder }, customer, products, terms);
    assert.equal(r.ok, false);
    assert.match(r.problems.join('|'), /role "dealer" does not match profile role "customer"/);
  });

  test('flags dealer lines below the minimum and unknown products', () => {
    const r = verifyOrder(
      { role: 'dealer', items: [{ productId: 'b', qty: 2, unitPrice: 80 }, { productId: 'zzz', qty: 1, unitPrice: 5 }], total: 165 },
      dealer, products, terms,
    );
    assert.match(r.problems.join('|'), /below the dealer minimum/);
    assert.match(r.problems.join('|'), /unknown product zzz/);
  });
});

describe('messages', () => {
  test('normalizePhone handles common Indian formats', () => {
    assert.equal(msg.normalizePhone('98765 43210'), '+919876543210');
    assert.equal(msg.normalizePhone('098765-43210'), '+919876543210');
    assert.equal(msg.normalizePhone('+91 98765 43210'), '+919876543210');
    assert.equal(msg.normalizePhone('12345'), null);
    assert.equal(msg.normalizePhone(undefined), null);
  });

  test('order texts include id, total in rupees and items', () => {
    const m = msg.orderPlaced('abcdef123', {
      userName: 'Cara', userEmail: 'c@x.dev', role: 'dealer', total: 18800,
      items: [{ name: 'RO', qty: 25 }], paymentMethod: 'cod', address: 'Kolkata',
    });
    assert.equal(m.customer.body, 'Thanks Cara! Order #ABCDEF for ₹18,800 is confirmed.');
    assert.equal(m.admin.title, 'New dealer order ₹18,800');
    assert.match(m.customer.email, /Items: RO × 25/);
    assert.match(m.customer.email, /Cash on delivery/);
    assert.equal(msg.orderPlaced('x', { total: 1, items: [] }).customer.body, 'Thanks! Order #X for ₹1 is confirmed.');
  });

  test('status SMS only for milestones', () => {
    assert.equal(msg.orderStatusChanged('o', { status: 'confirmed', total: 1 }).sendSms, false);
    assert.equal(msg.orderStatusChanged('o', { status: 'shipped', total: 1 }).sendSms, true);
    assert.equal(msg.orderStatusChanged('o', { status: 'shipped', total: 1 }).title, 'Order Shipped');
  });

  test('dealer approval wording', () => {
    assert.equal(msg.dealerStatusChanged({ dealerStatus: 'approved' }).title, 'Dealer account approved');
    assert.match(msg.dealerStatusChanged({ dealerStatus: 'rejected' }).body, /not approved/);
  });
});

describe('channels', () => {
  const okFetch = (calls) => async (url, init) => {
    calls.push({ url, init, body: JSON.parse(init.body) });
    return { ok: true, status: 200, text: async () => 'OK' };
  };

  test('sendEmail posts the EmailJS payload', async () => {
    const calls = [];
    const cfg = { serviceId: 's', templateId: 't', publicKey: 'pk', privateKey: 'sk' };
    assert.equal(await sendEmail(cfg, { to: 'a@x.dev', subject: 'Hi', message: 'Body' }, okFetch(calls)), true);
    assert.equal(calls[0].url, 'https://api.emailjs.com/api/v1.0/email/send');
    assert.deepEqual(calls[0].body, {
      service_id: 's', template_id: 't', user_id: 'pk', accessToken: 'sk',
      template_params: { to_email: 'a@x.dev', subject: 'Hi', message: 'Body' },
    });
  });

  test('sendEmail skips when unconfigured or no recipient, and survives errors', async () => {
    const calls = [];
    assert.equal(await sendEmail({}, { to: 'a@x.dev' }, okFetch(calls)), false);
    const cfg = { serviceId: 's', templateId: 't', publicKey: 'pk', privateKey: 'sk' };
    assert.equal(await sendEmail(cfg, { to: '' }, okFetch(calls)), false);
    assert.equal(calls.length, 0);
    const failing = async () => ({ ok: false, status: 403, text: async () => 'non-browser calls disabled' });
    assert.equal(await sendEmail(cfg, { to: 'a@x.dev', subject: 's', message: 'm' }, failing), false);
  });

  test('sendSms normalises the number and uses the device endpoint', async () => {
    const calls = [];
    assert.equal(await sendSms({ apiKey: 'k', deviceId: 'dev 1' }, { to: '9876543210', message: 'hi' }, okFetch(calls)), true);
    assert.equal(calls[0].url, 'https://api.textbee.dev/api/v1/gateway/devices/dev%201/send-sms');
    assert.equal(calls[0].init.headers['x-api-key'], 'k');
    assert.deepEqual(calls[0].body, { recipients: ['+919876543210'], message: 'hi' });
    assert.equal(await sendSms({ apiKey: 'k', deviceId: 'd' }, { to: '123', message: 'x' }, okFetch(calls)), false);
    assert.equal(await sendSms({}, { to: '9876543210', message: 'x' }, okFetch(calls)), false);
    assert.equal(calls.length, 1);
  });

  test('sendPush sends to all devices and prunes dead tokens', async () => {
    const tokens = { u1: ['t1', 't2'], u2: ['t3'] };
    const removed = [];
    const db = {
      doc: (path) => {
        const uid = path.split('/')[1];
        return {
          get: async () => ({ get: () => tokens[uid] }),
          update: async (data) => removed.push([uid, data.fcmTokens]),
        };
      },
    };
    let sent;
    const messaging = {
      sendEachForMulticast: async (m) => {
        sent = m;
        return {
          successCount: 2,
          responses: [
            { success: true },
            { success: false, error: { code: 'messaging/registration-token-not-registered' } },
            { success: true },
          ],
        };
      },
    };
    const FieldValue = { arrayRemove: (t) => ({ remove: t }) };
    const n = await sendPush(db, messaging, FieldValue, ['u1', 'u2', 'u1'], { title: 'T', body: 'B' });
    assert.equal(n, 2);
    assert.deepEqual(sent.tokens, ['t1', 't2', 't3']);
    assert.deepEqual(sent.notification, { title: 'T', body: 'B' });
    assert.deepEqual(removed, [['u1', { remove: 't2' }]]);
  });

  test('sendPush with no registered devices sends nothing', async () => {
    const db = { doc: () => ({ get: async () => ({ get: () => undefined }) }) };
    const messaging = { sendEachForMulticast: async () => assert.fail('should not send') };
    assert.equal(await sendPush(db, messaging, {}, ['u1'], { title: 'T', body: 'B' }), 0);
  });
});

describe('referrals', () => {
  test('generateCode is 7 readable characters', async () => {
    const { generateCode, CODE_LENGTH } = await import('../src/referral.js');
    for (let i = 0; i < 200; i++) {
      const c = generateCode();
      assert.equal(c.length, CODE_LENGTH);
      assert.match(c, /^[A-HJKMNP-Z2-9]+$/);
    }
    assert.equal(generateCode(() => 0), 'AAAAAAA');
  });

  test('normalizeCode matches the app', async () => {
    const { normalizeCode } = await import('../src/referral.js');
    assert.equal(normalizeCode(' ab-12 cd '), 'AB12CD');
    assert.equal(normalizeCode(undefined), '');
  });

  test('parseReferralSettings clamps to 0–90', async () => {
    const { parseReferralSettings } = await import('../src/referral.js');
    assert.deepEqual(parseReferralSettings(undefined), { refereePercent: 0, referrerPercent: 0 });
    assert.deepEqual(parseReferralSettings({ refereePercent: 150, referrerPercent: -5 }), { refereePercent: 90, referrerPercent: 0 });
  });

  test('couponProblem', async () => {
    const { couponProblem } = await import('../src/referral.js');
    const order = { couponId: 'c1', couponPercent: 10 };
    assert.equal(couponProblem({ status: 'available', percent: 10 }, order, 'o1'), null);
    assert.equal(couponProblem({ status: 'used', usedOrderId: 'o1', percent: 10 }, order, 'o1'), null);
    assert.match(couponProblem({ status: 'used', usedOrderId: 'o2', percent: 10 }, order, 'o1'), /already used/);
    assert.match(couponProblem({ status: 'available', percent: 5 }, order, 'o1'), /5% but order claims 10%/);
    assert.match(couponProblem(null, order, 'o1'), /unknown coupon c1/);
  });

  test('verifyOrder accepts a correct coupon discount', () => {
    const o = {
      role: 'customer', items: [{ productId: 'a', qty: 3, unitPrice: 1000 }],
      subtotal: 3000, couponId: 'c1', couponPercent: 10, discount: 300, total: 2700,
    };
    const r = verifyOrder(o, customer, { a: product }, terms, { percent: 10, problem: null });
    assert.deepEqual(r, { ok: true, expectedTotal: 2700, problems: [] });
  });

  test('verifyOrder rounds the discount like Dart', () => {
    // 999 × 12.5% = 124.875 → 125
    const o = {
      role: 'customer', items: [{ productId: 'x', qty: 1, unitPrice: 999 }],
      subtotal: 999, couponId: 'c', couponPercent: 12.5, discount: 125, total: 874,
    };
    assert.equal(verifyOrder(o, customer, { x: { retailPrice: 999 } }, terms, { percent: 12.5, problem: null }).ok, true);
  });

  test('verifyOrder flags a used coupon and expects full price', () => {
    const o = {
      role: 'customer', items: [{ productId: 'a', qty: 1, unitPrice: 1000 }],
      subtotal: 1000, couponId: 'c1', couponPercent: 10, discount: 100, total: 900,
    };
    const r = verifyOrder(o, customer, { a: product }, terms, { percent: 10, problem: 'coupon c1 was already used' });
    assert.equal(r.ok, false);
    assert.equal(r.expectedTotal, 1000);
    assert.match(r.problems.join('|'), /already used/);
  });

  test('verifyOrder flags an inflated discount', () => {
    const o = {
      role: 'customer', items: [{ productId: 'a', qty: 1, unitPrice: 1000 }],
      subtotal: 1000, couponId: 'c1', couponPercent: 10, discount: 500, total: 500,
    };
    const r = verifyOrder(o, customer, { a: product }, terms, { percent: 10, problem: null });
    assert.match(r.problems.join('|'), /discount 500, expected 100/);
  });

  test('referral reward message', () => {
    assert.equal(msg.referralRewarded('Cara', 5).body, 'Cara received their first order. You get 5% off your next order.');
  });
});
