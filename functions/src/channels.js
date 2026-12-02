// Delivery channels. Each one is optional: if its settings are empty it logs
// and skips, so the functions work with any subset of EmailJS / TextBee / FCM.
// Failures are logged, never thrown, so one bad channel doesn't block others
// and a notification problem never retries the whole trigger.
import * as logger from 'firebase-functions/logger';
import { normalizePhone } from './messages.js';

/**
 * EmailJS REST API. Needs, in the EmailJS dashboard:
 *  - Account → Security → "Allow EmailJS API for non-browser applications"
 *  - one template whose "To Email" is {{to_email}}, subject {{subject}},
 *    body {{message}}
 */
export async function sendEmail(cfg, { to, subject, message }, fetchImpl = fetch) {
  if (!cfg.serviceId || !cfg.templateId || !cfg.publicKey || !cfg.privateKey) {
    logger.info('EmailJS not configured; skipping email', { subject });
    return false;
  }
  if (!to) return false;
  try {
    const res = await fetchImpl('https://api.emailjs.com/api/v1.0/email/send', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        service_id: cfg.serviceId,
        template_id: cfg.templateId,
        user_id: cfg.publicKey,
        accessToken: cfg.privateKey,
        template_params: { to_email: to, subject, message },
      }),
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
    return true;
  } catch (e) {
    logger.error('EmailJS send failed', { subject, error: String(e) });
    return false;
  }
}

/** TextBee: sends SMS through your own Android phone running the TextBee app. */
export async function sendSms(cfg, { to, message }, fetchImpl = fetch) {
  if (!cfg.apiKey || !cfg.deviceId) {
    logger.info('TextBee not configured; skipping SMS');
    return false;
  }
  const phone = normalizePhone(to);
  if (!phone) {
    logger.warn('Skipping SMS: unrecognised phone number format');
    return false;
  }
  try {
    const res = await fetchImpl(
      `https://api.textbee.dev/api/v1/gateway/devices/${encodeURIComponent(cfg.deviceId)}/send-sms`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'x-api-key': cfg.apiKey },
        body: JSON.stringify({ recipients: [phone], message }),
      },
    );
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
    return true;
  } catch (e) {
    logger.error('TextBee send failed', { error: String(e) });
    return false;
  }
}

const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
  'messaging/invalid-argument',
]);

/**
 * FCM push to every device of the given users. Tokens FCM reports as dead
 * are removed from users/{uid}.fcmTokens.
 */
export async function sendPush(db, messaging, FieldValue, uids, { title, body, data = {} }) {
  const owners = []; // [token, uid]
  for (const uid of new Set(uids)) {
    const snap = await db.doc(`users/${uid}`).get();
    for (const t of snap.get('fcmTokens') ?? []) owners.push([t, uid]);
  }
  if (owners.length === 0) return 0;
  try {
    const res = await messaging.sendEachForMulticast({
      tokens: owners.map(([t]) => t),
      notification: { title, body },
      data,
      android: { priority: 'high' },
    });
    const dead = [];
    res.responses.forEach((r, i) => {
      if (!r.success && DEAD_TOKEN_CODES.has(r.error?.code)) dead.push(owners[i]);
    });
    await Promise.all(
      dead.map(([t, uid]) =>
        db.doc(`users/${uid}`).update({ fcmTokens: FieldValue.arrayRemove(t) }),
      ),
    );
    return res.successCount;
  } catch (e) {
    logger.error('FCM send failed', { error: String(e) });
    return 0;
  }
}
