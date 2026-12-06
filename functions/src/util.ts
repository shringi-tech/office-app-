/**
 * Shared helpers: Admin SDK handles, secrets and parameters, auth
 * assertions, input validation, rate limiting, hashing and batched deletes.
 */
import { createHash, createHmac, timingSafeEqual } from "node:crypto";
import { initializeApp, getApps } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import {
  DocumentReference,
  FieldValue,
  Query,
  Timestamp,
  getFirestore,
} from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { getStorage } from "firebase-admin/storage";
import { defineSecret, defineString } from "firebase-functions/params";
import { CallableOptions, CallableRequest, HttpsError } from "firebase-functions/v2/https";

if (getApps().length === 0) {
  initializeApp();
}

export const db = getFirestore();
export const auth = getAuth();
export const messaging = getMessaging();
export const storage = getStorage();
export { FieldValue, Timestamp };

export const REGION = "us-central1";

// Secrets held in Secret Manager. Never read these into logs.
export const GEMINI_API_KEY = defineSecret("GEMINI_API_KEY");
export const SMTP_USER = defineSecret("SMTP_USER");
export const SMTP_PASS = defineSecret("SMTP_PASS");
export const SMTP_HOST = defineSecret("SMTP_HOST");
export const AGORA_APP_ID = defineSecret("AGORA_APP_ID");
export const AGORA_APP_CERTIFICATE = defineSecret("AGORA_APP_CERTIFICATE");
export const POSTER_KEY_SECRET = defineSecret("POSTER_KEY_SECRET");

// Plain configuration, changeable without a code release.
export const GEMINI_MODEL = defineString("GEMINI_MODEL", { default: "gemini-2.5-flash" });

/** Base options for every callable: App Check enforced, fixed region. */
export function callableOptions(extra: Partial<CallableOptions> = {}): CallableOptions {
  return { region: REGION, enforceAppCheck: true, ...extra };
}

export const serverTime = (): FieldValue => FieldValue.serverTimestamp();

/** Returns the caller's uid or throws `unauthenticated`. */
export function requireAuth(req: CallableRequest<unknown>): string {
  const uid = req.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "You must be signed in to do this.");
  }
  return uid;
}

/**
 * Requires a signed-in caller whose email is verified, either through a
 * Google account (token claim) or through the server-issued email code.
 */
export async function requireVerified(req: CallableRequest<unknown>): Promise<string> {
  const uid = requireAuth(req);
  if (req.auth?.token.email_verified === true) return uid;
  const snap = await db.doc(`users/${uid}`).get();
  if (snap.get("emailVerified") === true) return uid;
  throw new HttpsError("permission-denied", "Please verify your email address first.");
}

/** Reads the request payload as a plain object. */
export function payload(req: CallableRequest<unknown>): Record<string, unknown> {
  const d = req.data;
  if (d === null || d === undefined) return {};
  if (typeof d !== "object" || Array.isArray(d)) {
    throw new HttpsError("invalid-argument", "The request body must be an object.");
  }
  return d as Record<string, unknown>;
}

interface StrOpts {
  min?: number;
  max: number;
  trim?: boolean;
  pattern?: RegExp;
}

export function reqString(data: Record<string, unknown>, key: string, opts: StrOpts): string {
  const raw = data[key];
  if (typeof raw !== "string") {
    throw new HttpsError("invalid-argument", `'${key}' must be a string.`);
  }
  const value = opts.trim === false ? raw : raw.trim();
  const min = opts.min ?? 1;
  if (value.length < min || value.length > opts.max) {
    throw new HttpsError(
      "invalid-argument",
      `'${key}' must be between ${min} and ${opts.max} characters.`,
    );
  }
  if (opts.pattern && !opts.pattern.test(value)) {
    throw new HttpsError("invalid-argument", `'${key}' has an invalid format.`);
  }
  return value;
}

export function optString(
  data: Record<string, unknown>,
  key: string,
  opts: StrOpts,
): string | undefined {
  if (data[key] === undefined || data[key] === null || data[key] === "") return undefined;
  return reqString(data, key, opts);
}

export function reqBool(data: Record<string, unknown>, key: string): boolean {
  const v = data[key];
  if (typeof v !== "boolean") {
    throw new HttpsError("invalid-argument", `'${key}' must be true or false.`);
  }
  return v;
}

export function optBool(data: Record<string, unknown>, key: string): boolean | undefined {
  if (data[key] === undefined || data[key] === null) return undefined;
  return reqBool(data, key);
}

export function reqInt(
  data: Record<string, unknown>,
  key: string,
  min: number,
  max: number,
): number {
  const v = data[key];
  if (typeof v !== "number" || !Number.isInteger(v) || v < min || v > max) {
    throw new HttpsError("invalid-argument", `'${key}' must be a whole number from ${min} to ${max}.`);
  }
  return v;
}

export function reqEnum<T extends string>(
  data: Record<string, unknown>,
  key: string,
  allowed: readonly T[],
): T {
  const v = data[key];
  if (typeof v !== "string" || !(allowed as readonly string[]).includes(v)) {
    throw new HttpsError("invalid-argument", `'${key}' must be one of: ${allowed.join(", ")}.`);
  }
  return v as T;
}

/** Firestore document id or Auth uid: no slashes, sensible length. */
export const ID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

export function reqId(data: Record<string, unknown>, key: string): string {
  return reqString(data, key, { max: 128, pattern: ID_PATTERN });
}

/**
 * Fixed-window rate limiter backed by `rate_limits/{key}`.
 * Throws `resource-exhausted` when the caller is over the limit.
 */
export async function rateLimit(key: string, max: number, windowMs: number): Promise<void> {
  const ref = db.collection("rate_limits").doc(key);
  const allowed = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const now = Date.now();
    const start = (snap.get("windowStart") as Timestamp | undefined)?.toMillis() ?? 0;
    const count = (snap.get("count") as number | undefined) ?? 0;
    if (!snap.exists || now - start >= windowMs) {
      tx.set(ref, { count: 1, windowStart: Timestamp.fromMillis(now) });
      return true;
    }
    if (count >= max) return false;
    tx.update(ref, { count: count + 1 });
    return true;
  });
  if (!allowed) {
    throw new HttpsError("resource-exhausted", "You have reached the limit for now. Please try again later.");
  }
}

export const HOUR_MS = 60 * 60 * 1000;
export const DAY_MS = 24 * HOUR_MS;

export function sha256Hex(value: string): string {
  return createHash("sha256").update(value).digest("hex");
}

export function hmacHex(secret: string, value: string): string {
  return createHmac("sha256", secret).update(value).digest("hex");
}

/** Constant-time comparison of two hex strings. */
export function safeEqualHex(a: string, b: string): boolean {
  const ab = Buffer.from(a, "hex");
  const bb = Buffer.from(b, "hex");
  return ab.length === bb.length && timingSafeEqual(ab, bb);
}

/** Reads the poster key secret and fails clearly if it is missing. */
export function posterSecret(): string {
  const s = POSTER_KEY_SECRET.value();
  if (!s) throw new HttpsError("failed-precondition", "Server is not configured.");
  return s;
}

/** Deletes every document a query returns, in batches of up to 400. */
export async function deleteQuery(query: Query, batchSize = 400): Promise<number> {
  let total = 0;
  for (;;) {
    const snap = await query.limit(batchSize).get();
    if (snap.empty) return total;
    const batch = db.batch();
    snap.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();
    total += snap.size;
    if (snap.size < batchSize) return total;
  }
}

/** Deletes a list of references in batches. */
export async function deleteRefs(refs: DocumentReference[]): Promise<void> {
  for (let i = 0; i < refs.length; i += 400) {
    const batch = db.batch();
    refs.slice(i, i + 400).forEach((r) => batch.delete(r));
    await batch.commit();
  }
}

/** Splits an array into chunks of the given size. */
export function chunk<T>(items: T[], size: number): T[][] {
  const out: T[][] = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
}

/** Display name and avatar from the public profile, with safe defaults. */
export async function profileOf(uid: string): Promise<{ name: string; avatar: string }> {
  const snap = await db.doc(`public_profiles/${uid}`).get();
  const name = snap.get("name");
  const avatar = snap.get("profilePicUrl");
  return {
    name: typeof name === "string" && name.trim() ? name.trim() : "Someone",
    avatar: typeof avatar === "string" ? avatar : "",
  };
}

/** Sorted pair chat id, as defined in the contract. */
export function chatIdFor(a: string, b: string): string {
  return [a, b].sort().join("_");
}

/** True when an error from the Admin SDK means the document was missing. */
export function isNotFound(err: unknown): boolean {
  const code = (err as { code?: unknown })?.code;
  return code === 5 || code === "not-found" || code === 404;
}

/** Updates a document but ignores the case where it no longer exists. */
export async function updateIfExists(
  ref: DocumentReference,
  data: Record<string, unknown>,
): Promise<void> {
  try {
    await ref.update(data);
  } catch (err) {
    if (!isNotFound(err)) throw err;
  }
}

export function truncate(text: string, max: number): string {
  return text.length <= max ? text : `${text.slice(0, Math.max(0, max - 3)).trimEnd()}...`;
}
