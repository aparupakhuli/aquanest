// Server-side copy of the app's pricing rules (lib/models/dealer_pricing.dart).
// Keep the two in sync: the same cases are tested on both sides.

/** Parses settings/dealerPricing the same way DealerPricing.fromMap does. */
export function parsePricing(data) {
  const moq = Math.trunc(Number(data?.minOrderQty ?? 1)) || 1;
  const tiers = (Array.isArray(data?.tiers) ? data.tiers : [])
    .filter((t) => t && typeof t === 'object')
    .map((t) => ({ minQty: Math.trunc(Number(t.minQty) || 0), discountPercent: Number(t.discountPercent) || 0 }))
    .filter((t) => t.minQty >= 1 && t.discountPercent > 0)
    .sort((a, b) => a.minQty - b.minQty);
  return { minOrderQty: Math.max(1, moq), tiers };
}

export function discountFor(pricing, qty) {
  let best = 0;
  for (const t of pricing.tiers) if (qty >= t.minQty) best = t.discountPercent;
  return best;
}

const isApprovedDealer = (user) => user?.role === 'dealer' && user?.dealerStatus === 'approved';

// Dart's double.round() rounds half away from zero; Math.round rounds half up.
export const roundHalfAwayFromZero = (x) => Math.sign(x) * Math.round(Math.abs(x));

/** Unit price for one line, exactly as LinePrice.of computes it. */
export function linePrice(product, user, qty, pricing) {
  const dealer = isApprovedDealer(user);
  const list = dealer ? product.wholesalePrice : product.retailPrice;
  const discount = dealer ? discountFor(pricing, qty) : 0;
  return {
    unitPrice: roundHalfAwayFromZero((list * (100 - discount)) / 100),
    belowMinimum: dealer && qty < pricing.minOrderQty,
  };
}

/**
 * Re-prices an order from the catalogue. Returns { ok, expectedTotal, problems }.
 * Prices are compared against the *current* catalogue, so a price edit made
 * seconds before an order can show up as a mismatch: admins review those.
 *
 * [coupon] is { percent, problem } when the order used a referral coupon:
 * percent is what the coupon is really worth, problem is set if it can't be used.
 */
export function verifyOrder(order, user, productsById, pricing, coupon = null) {
  const problems = [];
  if (order.role !== (user?.role ?? 'customer')) {
    problems.push(`order role "${order.role}" does not match profile role "${user?.role}"`);
  }
  let expectedTotal = 0;
  for (const item of order.items ?? []) {
    const product = productsById[item.productId];
    const qty = Math.trunc(Number(item.qty) || 0);
    if (!product) {
      problems.push(`unknown product ${item.productId}`);
      continue;
    }
    if (qty < 1) problems.push(`invalid quantity for ${item.productId}`);
    const { unitPrice, belowMinimum } = linePrice(product, user, qty, pricing);
    if (belowMinimum) problems.push(`${item.productId} is below the dealer minimum (${pricing.minOrderQty})`);
    if (Number(item.unitPrice) !== unitPrice) {
      problems.push(`${item.productId} priced ${item.unitPrice}, expected ${unitPrice}`);
    }
    expectedTotal += unitPrice * qty;
  }
  const subtotal = expectedTotal;
  if (order.subtotal !== undefined && Number(order.subtotal) !== subtotal) {
    problems.push(`subtotal ${order.subtotal}, expected ${subtotal}`);
  }
  if (order.couponId) {
    if (coupon?.problem) problems.push(coupon.problem);
    const discount = coupon && !coupon.problem
      ? roundHalfAwayFromZero((subtotal * coupon.percent) / 100)
      : 0;
    if (Number(order.discount ?? 0) !== discount) {
      problems.push(`discount ${order.discount}, expected ${discount}`);
    }
    expectedTotal = subtotal - discount;
  }
  if (Number(order.total) !== expectedTotal) {
    problems.push(`total ${order.total}, expected ${expectedTotal}`);
  }
  return { ok: problems.length === 0, expectedTotal, problems };
}
