// Referral rules shared by the triggers (pure, tested in test/logic.test.js).
import { randomInt } from 'node:crypto';

// No 0/O or 1/I/L so codes are easy to read out and type.
const ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
export const CODE_LENGTH = 7;

export function generateCode(rand = randomInt) {
  let code = '';
  for (let i = 0; i < CODE_LENGTH; i++) code += ALPHABET[rand(ALPHABET.length)];
  return code;
}

/** Same cleaning as the app's normalizeReferralCode. */
export const normalizeCode = (raw) => String(raw ?? '').toUpperCase().replace(/[^A-Z0-9]/g, '');

const pct = (v) => Math.min(90, Math.max(0, Number(v) || 0));

/** settings/referral, parsed like ReferralSettings.fromMap. */
export function parseReferralSettings(data) {
  return { refereePercent: pct(data?.refereePercent), referrerPercent: pct(data?.referrerPercent) };
}

/**
 * Whether a coupon (as read in the redeeming transaction) may pay for this
 * order. A coupon already used *by this same order* counts as valid, so a
 * retried trigger doesn't flag its own order.
 */
export function couponProblem(coupon, order, orderId) {
  if (!coupon) return `unknown coupon ${order.couponId}`;
  const usable = coupon.status === 'available' || (coupon.status === 'used' && coupon.usedOrderId === orderId);
  if (!usable) return `coupon ${order.couponId} was already used`;
  if (Number(coupon.percent) !== Number(order.couponPercent)) {
    return `coupon is ${coupon.percent}% but order claims ${order.couponPercent}%`;
  }
  return null;
}
