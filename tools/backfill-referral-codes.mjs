// Gives a referral code to every user who doesn't have one yet: accounts made
// before the onUserCreated Cloud Function was deployed.
//   cd tools && npm run referral-codes
// Safe to re-run: users with a code are skipped.
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { generateCode } from '../functions/src/referral.js';

if (!process.env.FIREBASE_PROJECT_ID) {
  console.error('Set FIREBASE_PROJECT_ID in tools/.env');
  process.exit(1);
}
initializeApp({ credential: applicationDefault(), projectId: process.env.FIREBASE_PROJECT_ID });
const db = getFirestore();
const ALREADY_EXISTS = 6;

async function reserve(uid) {
  for (let attempt = 0; attempt < 5; attempt++) {
    const code = generateCode();
    try {
      await db.doc(`referralCodes/${code}`).create({ uid, createdAt: FieldValue.serverTimestamp() });
      return code;
    } catch (e) {
      if (e.code !== ALREADY_EXISTS) throw e;
    }
  }
  throw new Error(`No free code for ${uid}`);
}

const users = await db.collection('users').get();
const todo = users.docs.filter((d) => !d.get('referralCode'));
console.log(`${users.size} users, ${todo.length} without a referral code`);
for (const d of todo) {
  const code = await reserve(d.id);
  await d.ref.update({ referralCode: code });
  console.log(`✔ ${d.id} → ${code}`);
}
