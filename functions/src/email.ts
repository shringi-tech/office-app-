/**
 * Server-issued email verification codes. Codes are six digits, stored
 * only as a salted SHA-256 hash, expire after ten minutes, allow five
 * attempts and five sends per hour. Codes are never logged.
 */
import { randomInt } from "node:crypto";
import nodemailer from "nodemailer";
import { logger } from "firebase-functions/v2";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import {
  HOUR_MS,
  SMTP_HOST,
  SMTP_PASS,
  SMTP_USER,
  Timestamp,
  auth,
  callableOptions,
  db,
  payload,
  rateLimit,
  reqString,
  requireAuth,
  safeEqualHex,
  sha256Hex,
} from "./util";

const CODE_TTL_MS = 10 * 60 * 1000;
const MAX_ATTEMPTS = 5;
const MAX_SENDS_PER_HOUR = 5;

function hashCode(uid: string, code: string): string {
  return sha256Hex(`${uid}:${code}`);
}

async function sendCodeMail(to: string, code: string): Promise<void> {
  const user = SMTP_USER.value();
  const pass = SMTP_PASS.value();
  const host = SMTP_HOST.value();
  if (!user || !pass || !host) {
    throw new HttpsError("failed-precondition", "Email service is not configured.");
  }
  const transporter = nodemailer.createTransport({
    host,
    port: 465,
    secure: true,
    auth: { user, pass },
  });
  await transporter.sendMail({
    from: `"Office Lafada" <${user}>`,
    to,
    subject: "Your Office Lafada verification code",
    text:
      `Your Office Lafada verification code is ${code}.\n\n` +
      "It expires in 10 minutes. Do not share this code with anyone.\n" +
      "If you did not create an account, you can ignore this email.",
    html:
      "<div style=\"font-family:Arial,sans-serif;max-width:520px;padding:20px\">" +
      "<h2 style=\"color:#00adb5\">Verify your email</h2>" +
      "<p>Use this code to finish creating your Office Lafada account:</p>" +
      `<p style="font-size:28px;font-weight:bold;letter-spacing:6px">${code}</p>` +
      "<p style=\"color:#666;font-size:12px\">The code expires in 10 minutes. " +
      "Do not share it with anyone.</p></div>",
  });
}

export const requestEmailVerification = onCall(
  callableOptions({ secrets: [SMTP_USER, SMTP_PASS, SMTP_HOST] }),
  async (req) => {
    const uid = requireAuth(req);
    const userRecord = await auth.getUser(uid);
    const email = userRecord.email;
    if (!email) {
      throw new HttpsError("failed-precondition", "Your account has no email address.");
    }
    const userDoc = await db.doc(`users/${uid}`).get();
    if (userRecord.emailVerified || userDoc.get("emailVerified") === true) {
      throw new HttpsError("already-exists", "Your email address is already verified.");
    }

    // Per-address limit, in addition to the per-account limit below.
    await rateLimit(`email_addr_${sha256Hex(email.toLowerCase())}`, MAX_SENDS_PER_HOUR, HOUR_MS);

    const code = String(randomInt(0, 1_000_000)).padStart(6, "0");
    const ref = db.doc(`email_codes/${uid}`);
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const now = Date.now();
      let windowStart = (snap.get("windowStart") as Timestamp | undefined)?.toMillis() ?? 0;
      let sentCount = (snap.get("sentCount") as number | undefined) ?? 0;
      if (now - windowStart >= HOUR_MS) {
        windowStart = now;
        sentCount = 0;
      }
      if (sentCount >= MAX_SENDS_PER_HOUR) {
        throw new HttpsError("resource-exhausted", "Too many codes requested. Please try again in an hour.");
      }
      tx.set(ref, {
        hash: hashCode(uid, code),
        expiresAt: Timestamp.fromMillis(now + CODE_TTL_MS),
        attempts: 0,
        sentCount: sentCount + 1,
        windowStart: Timestamp.fromMillis(windowStart),
      });
    });

    try {
      await sendCodeMail(email, code);
    } catch (err) {
      if (err instanceof HttpsError) throw err;
      logger.error("Verification email could not be sent", { uid, error: (err as Error).message });
      throw new HttpsError("unavailable", "We could not send the email. Please try again shortly.");
    }
    return { sent: true, expiresInMinutes: 10 };
  },
);

export const verifyEmailCode = onCall(callableOptions(), async (req) => {
  const uid = requireAuth(req);
  const code = reqString(payload(req), "code", { min: 6, max: 6, pattern: /^\d{6}$/ });
  const ref = db.doc(`email_codes/${uid}`);

  type Outcome = "ok" | "missing" | "expired" | "locked" | "wrong";
  const result = await db.runTransaction<{ outcome: Outcome; left: number }>(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists || typeof snap.get("hash") !== "string" || !snap.get("hash")) {
      return { outcome: "missing", left: 0 };
    }
    const attempts = (snap.get("attempts") as number | undefined) ?? 0;
    const expiresAt = (snap.get("expiresAt") as Timestamp | undefined)?.toMillis() ?? 0;
    if (Date.now() > expiresAt) return { outcome: "expired", left: 0 };
    if (attempts >= MAX_ATTEMPTS) return { outcome: "locked", left: 0 };
    if (safeEqualHex(snap.get("hash") as string, hashCode(uid, code))) {
      // Invalidate the code but keep the send window for rate limiting.
      tx.update(ref, { hash: "", attempts: attempts + 1, expiresAt: Timestamp.fromMillis(0) });
      return { outcome: "ok", left: 0 };
    }
    tx.update(ref, { attempts: attempts + 1 });
    return { outcome: "wrong", left: MAX_ATTEMPTS - attempts - 1 };
  });

  switch (result.outcome) {
  case "missing":
    throw new HttpsError("not-found", "No active code. Please request a new one.");
  case "expired":
    throw new HttpsError("deadline-exceeded", "This code has expired. Please request a new one.");
  case "locked":
    throw new HttpsError("resource-exhausted", "Too many wrong attempts. Please request a new code.");
  case "wrong":
    throw new HttpsError("invalid-argument", "The code is incorrect.", { attemptsLeft: result.left });
  default:
    break;
  }

  await db.doc(`users/${uid}`).set({ emailVerified: true }, { merge: true });
  await auth.updateUser(uid, { emailVerified: true });
  return { verified: true };
});
