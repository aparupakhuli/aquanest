import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { test } from 'node:test';
import { cloudinarySignature, generatePassword, imagePrompt, testEmail } from './lib.mjs';

test('cloudinarySignature matches the documented algorithm', () => {
  // Example from Cloudinary's "Generating authentication signatures" docs.
  const sig = cloudinarySignature(
    { eager: 'w_400,h_300,c_pad|w_260,h_200,c_crop', public_id: 'sample_image', timestamp: 1315060510, file: 'x', api_key: 'k' },
    'abcd',
  );
  const expected = createHash('sha1')
    .update('eager=w_400,h_300,c_pad|w_260,h_200,c_crop&public_id=sample_image&timestamp=1315060510abcd')
    .digest('hex');
  assert.equal(sig, expected);
  assert.equal(sig, 'bfd09f95f331f558cbd1320e67aa8d488770583e');
});

test('generatePassword mixes character classes and avoids look-alikes', () => {
  for (let i = 0; i < 50; i++) {
    const p = generatePassword();
    assert.equal(p.length, 14);
    assert.match(p, /[A-Z]/);
    assert.match(p, /[a-z]/);
    assert.match(p, /[2-9]/);
    assert.doesNotMatch(p, /[0O1lI]/);
  }
});

test('testEmail uses plus-addressing', () => {
  assert.equal(testEmail('me@example.com', 'admin'), 'me+admin@example.com');
  assert.throws(() => testEmail('nope', 'admin'));
});

test('imagePrompt names the product and asks for a plain background', () => {
  const p = imagePrompt({ name: 'AquaPure RO 7L', category: 'Purifiers' });
  assert.match(p, /AquaPure RO 7L/);
  assert.match(p, /white background/);
});
