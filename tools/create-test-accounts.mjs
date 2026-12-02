// Creates (or resets) the three demo logins: admin, approved dealer, customer.
//   cd tools && npm run accounts
// Needs GOOGLE_APPLICATION_CREDENTIALS, FIREBASE_PROJECT_ID and TEST_EMAIL_BASE
// in tools/.env. Passwords are freshly generated on every run and written to
// tools/test-accounts.txt (git-ignored): share them, don't commit them.
import { writeFileSync } from 'node:fs';
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { TEST_ACCOUNTS, generatePassword, testEmail } from './lib.mjs';

const { FIREBASE_PROJECT_ID, TEST_EMAIL_BASE } = process.env;
if (!FIREBASE_PROJECT_ID || !TEST_EMAIL_BASE) {
  console.error('Set FIREBASE_PROJECT_ID and TEST_EMAIL_BASE in tools/.env');
  process.exit(1);
}

initializeApp({ credential: applicationDefault(), projectId: FIREBASE_PROJECT_ID });
const auth = getAuth();
const db = getFirestore();

const lines = [`AquaNest test accounts (${FIREBASE_PROJECT_ID}), generated ${new Date().toISOString()}`, ''];
for (const acct of TEST_ACCOUNTS) {
  const email = testEmail(TEST_EMAIL_BASE, acct.key);
  const password = generatePassword();
  let user;
  try {
    user = await auth.getUserByEmail(email);
    await auth.updateUser(user.uid, { password, displayName: acct.name, disabled: false });
    console.log(`reset   ${acct.key.padEnd(8)} ${email}`);
  } catch (e) {
    if (e.code !== 'auth/user-not-found') throw e;
    user = await auth.createUser({ email, password, displayName: acct.name, emailVerified: true });
    console.log(`created ${acct.key.padEnd(8)} ${email}`);
  }
  const ref = db.doc(`users/${user.uid}`);
  const existing = await ref.get();
  await ref.set(
    {
      name: acct.name,
      email,
      phone: acct.phone,
      role: acct.role,
      dealerStatus: acct.dealerStatus,
      ...(existing.exists ? {} : { createdAt: FieldValue.serverTimestamp() }),
    },
    { merge: true },
  );
  lines.push(`${acct.key.padEnd(9)} ${email}  /  ${password}`);
}
writeFileSync(new URL('./test-accounts.txt', import.meta.url), lines.join('\n') + '\n', { mode: 0o600 });
console.log('\nPasswords written to tools/test-accounts.txt');
