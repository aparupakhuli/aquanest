// Pure helpers for the admin scripts (tested in lib.test.mjs).
import { createHash, randomInt } from 'node:crypto';

/** Prompt for a clean e-commerce product shot. */
export function imagePrompt(product) {
  return (
    `Professional e-commerce product photo of a ${product.name} ` +
    `(${product.category}), single item centred on a plain white background, ` +
    'soft studio lighting, sharp focus, no text, no logos, no people'
  );
}

/**
 * Cloudinary signed-upload signature: sort the params (excluding file,
 * api_key, resource_type), join as k=v with &, append the secret, SHA-1.
 */
export function cloudinarySignature(params, apiSecret) {
  const toSign = Object.keys(params)
    .filter((k) => !['file', 'api_key', 'resource_type', 'cloud_name'].includes(k))
    .filter((k) => params[k] !== undefined && params[k] !== '')
    .sort()
    .map((k) => `${k}=${params[k]}`)
    .join('&');
  return createHash('sha1').update(toSign + apiSecret).digest('hex');
}

/** 14-character password with upper, lower, digits; no look-alike characters. */
export function generatePassword(length = 14) {
  const sets = ['ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnpqrstuvwxyz', '23456789'];
  const all = sets.join('');
  const chars = sets.map((s) => s[randomInt(s.length)]);
  while (chars.length < length) chars.push(all[randomInt(all.length)]);
  for (let i = chars.length - 1; i > 0; i--) {
    const j = randomInt(i + 1);
    [chars[i], chars[j]] = [chars[j], chars[i]];
  }
  return chars.join('');
}

/** users/{uid} profile for each demo role, matching what the app writes. */
export const TEST_ACCOUNTS = [
  { key: 'admin', name: 'Demo Admin', role: 'admin', dealerStatus: 'none', phone: '' },
  { key: 'dealer', name: 'Demo Dealer', role: 'dealer', dealerStatus: 'approved', phone: '' },
  { key: 'customer', name: 'Demo Customer', role: 'customer', dealerStatus: 'none', phone: '' },
];

/** demo+admin@example.com style addresses from one base mailbox. */
export function testEmail(base, key) {
  const [user, domain] = base.split('@');
  if (!user || !domain) throw new Error(`Invalid TEST_EMAIL_BASE: ${base}`);
  return `${user}+${key}@${domain}`;
}
