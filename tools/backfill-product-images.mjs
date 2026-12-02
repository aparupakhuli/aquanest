// Generates a product image for every product with an empty imageUrl:
// Hugging Face text-to-image → Cloudinary (signed upload) → products/{id}.imageUrl
//   cd tools && npm run images              # all missing
//   cd tools && npm run images -- --limit 3 # try a few first
//   cd tools && npm run images -- --dry-run # list what would be done
// Safe to re-run: products that already have an image are skipped.
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { cloudinarySignature, imagePrompt } from './lib.mjs';

const env = process.env;
const required = ['FIREBASE_PROJECT_ID', 'HF_TOKEN', 'CLOUDINARY_CLOUD_NAME', 'CLOUDINARY_API_KEY', 'CLOUDINARY_API_SECRET'];
const missing = required.filter((k) => !env[k]);
if (missing.length) {
  console.error(`Missing in tools/.env: ${missing.join(', ')}`);
  process.exit(1);
}
const model = env.HF_MODEL || 'black-forest-labs/FLUX.1-schnell';
const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run');
const limitAt = args.indexOf('--limit');
const limit = limitAt >= 0 ? Number(args[limitAt + 1]) : Infinity;

initializeApp({ credential: applicationDefault(), projectId: env.FIREBASE_PROJECT_ID });
const db = getFirestore();

async function generate(prompt, attempt = 1) {
  const res = await fetch(`https://router.huggingface.co/hf-inference/models/${model}`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${env.HF_TOKEN}`, 'Content-Type': 'application/json', Accept: 'image/png' },
    body: JSON.stringify({ inputs: prompt }),
  });
  // 503 = model loading, 429 = rate limited: wait and retry a few times.
  if ((res.status === 503 || res.status === 429) && attempt < 5) {
    await new Promise((r) => setTimeout(r, 10000 * attempt));
    return generate(prompt, attempt + 1);
  }
  if (!res.ok) throw new Error(`Hugging Face HTTP ${res.status}: ${(await res.text()).slice(0, 200)}`);
  const type = res.headers.get('content-type') ?? '';
  if (!type.startsWith('image/')) throw new Error(`Hugging Face returned ${type}, not an image`);
  return { bytes: Buffer.from(await res.arrayBuffer()), type };
}

async function upload({ bytes, type }, publicId) {
  const params = {
    folder: 'aquanest/products',
    public_id: publicId,
    overwrite: 'true',
    timestamp: Math.floor(Date.now() / 1000),
  };
  const form = new FormData();
  for (const [k, v] of Object.entries(params)) form.append(k, String(v));
  form.append('api_key', env.CLOUDINARY_API_KEY);
  form.append('signature', cloudinarySignature(params, env.CLOUDINARY_API_SECRET));
  form.append('file', new Blob([bytes], { type }), `${publicId}.png`);
  const res = await fetch(`https://api.cloudinary.com/v1_1/${env.CLOUDINARY_CLOUD_NAME}/image/upload`, {
    method: 'POST',
    body: form,
  });
  const json = await res.json();
  if (!res.ok) throw new Error(`Cloudinary HTTP ${res.status}: ${json.error?.message}`);
  // Deliver a resized, auto-format version to keep the app fast.
  return json.secure_url.replace('/image/upload/', '/image/upload/f_auto,q_auto,w_800/');
}

const snap = await db.collection('products').get();
const todo = snap.docs.filter((d) => !d.get('imageUrl')).slice(0, limit);
console.log(`${snap.size} products, ${todo.length} to process${dryRun ? ' (dry run)' : ''}`);

let done = 0;
const failed = [];
for (const doc of todo) {
  const product = doc.data();
  if (dryRun) {
    console.log(`- ${doc.id}: ${imagePrompt(product)}`);
    continue;
  }
  try {
    const url = await upload(await generate(imagePrompt(product)), doc.id);
    await doc.ref.update({ imageUrl: url });
    done++;
    console.log(`✔ ${doc.id}`);
  } catch (e) {
    failed.push(doc.id);
    console.error(`✖ ${doc.id}: ${e.message}`);
  }
}
if (!dryRun) {
  console.log(`\n${done} updated, ${failed.length} failed${failed.length ? ': ' + failed.join(', ') : ''}`);
  process.exitCode = failed.length ? 1 : 0;
}
