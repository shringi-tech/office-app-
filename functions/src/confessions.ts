/**
 * Confession Zone. Public documents carry no user identifier: the poster
 * is identified only by an HMAC poster key, and the real owner sits in
 * `confession_owners`, which clients can never read.
 */
import { randomInt } from "node:crypto";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { onDocumentWritten } from "firebase-functions/v2/firestore";
import { isUrgent, violatesWordList } from "./moderation";
import {
  FieldValue,
  HOUR_MS,
  POSTER_KEY_SECRET,
  REGION,
  callableOptions,
  db,
  hmacHex,
  payload,
  posterSecret,
  rateLimit,
  reqBool,
  reqId,
  reqString,
  requireVerified,
  serverTime,
} from "./util";

const REACTIONS = ["laugh", "sad", "skull", "handshake", "fire"] as const;

export function posterKeyFor(secret: string, uid: string): string {
  return hmacHex(secret, `poster:${uid}`);
}

/** Stable per-confession pseudonym and avatar seed for a commenter. */
export function pseudonymFor(secret: string, uid: string, confessionId: string): { pseudonym: string; avatarSeed: number } {
  const h = hmacHex(secret, `${uid}:${confessionId}`);
  const n = parseInt(h.slice(0, 8), 16);
  const seed = parseInt(h.slice(8, 16), 16);
  return { pseudonym: `Anonymous #${(n % 9000) + 1000}`, avatarSeed: seed % 1_000_000 };
}

export const createConfession = onCall(
  callableOptions({ secrets: [POSTER_KEY_SECRET] }),
  async (req) => {
    const uid = await requireVerified(req);
    const data = payload(req);
    const text = reqString(data, "text", { min: 3, max: 1000 });
    const savedToActivity = reqBool(data, "savedToActivity");
    await rateLimit(`confession_${uid}`, 10, HOUR_MS);

    const secret = posterSecret();
    const ref = db.collection("confessions").doc();
    const urgent = isUrgent(text);

    if (!urgent && violatesWordList(text)) {
      throw new HttpsError(
        "invalid-argument",
        "Your confession contains words that are not allowed. Please rephrase it.",
        { reason: "moderation" },
      );
    }

    const batch = db.batch();
    batch.set(ref, {
      text,
      avatarSeed: randomInt(0, 1_000_000),
      posterKey: posterKeyFor(secret, uid),
      reactions: { laugh: 0, sad: 0, skull: 0, handshake: 0, fire: 0 },
      commentCount: 0,
      reportCount: 0,
      // Urgent content is held back from the feed until reviewed.
      hidden: urgent,
      createdAt: serverTime(),
    });
    batch.set(db.doc(`confession_owners/${ref.id}`), { uid, savedToActivity });
    if (savedToActivity) {
      batch.set(db.doc(`users/${uid}/savedConfessions/${ref.id}`), { text, createdAt: serverTime() });
    }
    if (urgent) {
      batch.set(db.doc(`reports/confession_${ref.id}`), {
        targetType: "confession",
        targetId: ref.id,
        count: 0,
        status: "urgent",
        createdAt: serverTime(),
      });
    }
    await batch.commit();

    if (urgent) {
      throw new HttpsError(
        "failed-precondition",
        "Your post has been held for review. If you are going through a hard time, please reach out " +
          "to someone you trust or a helpline such as Tele-MANAS on 14416.",
        { reason: "support", id: ref.id },
      );
    }
    return { id: ref.id };
  },
);

export const deleteConfession = onCall(callableOptions(), async (req) => {
  const uid = await requireVerified(req);
  const id = reqId(payload(req), "id");
  const ownerRef = db.doc(`confession_owners/${id}`);
  const owner = await ownerRef.get();
  if (!owner.exists || owner.get("uid") !== uid) {
    throw new HttpsError("permission-denied", "You can only delete your own confession.");
  }
  await db.recursiveDelete(db.doc(`confessions/${id}`));
  const batch = db.batch();
  batch.delete(ownerRef);
  batch.delete(db.doc(`users/${uid}/savedConfessions/${id}`));
  await batch.commit();
  return { deleted: true };
});

export const addConfessionComment = onCall(
  callableOptions({ secrets: [POSTER_KEY_SECRET] }),
  async (req) => {
    const uid = await requireVerified(req);
    const data = payload(req);
    const id = reqId(data, "id");
    const text = reqString(data, "text", { max: 500 });
    await rateLimit(`confession_comment_${uid}`, 60, HOUR_MS);
    if (violatesWordList(text)) {
      throw new HttpsError("invalid-argument", "Your reply contains words that are not allowed.", {
        reason: "moderation",
      });
    }
    const confessionRef = db.doc(`confessions/${id}`);
    const { pseudonym, avatarSeed } = pseudonymFor(posterSecret(), uid, id);
    const commentRef = confessionRef.collection("comments").doc();
    await db.runTransaction(async (tx) => {
      const confession = await tx.get(confessionRef);
      if (!confession.exists || confession.get("hidden") === true) {
        throw new HttpsError("not-found", "This confession is no longer available.");
      }
      tx.set(commentRef, { pseudonym, avatarSeed, text, createdAt: serverTime() });
      tx.update(confessionRef, { commentCount: FieldValue.increment(1) });
    });
    return { id: commentRef.id, pseudonym };
  },
);

export const blockConfessionPoster = onCall(callableOptions(), async (req) => {
  const uid = await requireVerified(req);
  const id = reqId(payload(req), "id");
  const confession = await db.doc(`confessions/${id}`).get();
  const posterKey = confession.get("posterKey");
  if (!confession.exists || typeof posterKey !== "string") {
    throw new HttpsError("not-found", "This confession is no longer available.");
  }
  await db.doc(`users/${uid}`).set(
    { blockedPosterKeys: FieldValue.arrayUnion(posterKey) },
    { merge: true },
  );
  return { blocked: true };
});

export const getMyPosterKey = onCall(
  callableOptions({ secrets: [POSTER_KEY_SECRET] }),
  async (req) => {
    const uid = await requireVerified(req);
    return { posterKey: posterKeyFor(posterSecret(), uid) };
  },
);

/** Recomputes the five reaction counters from the reactions subcollection. */
export const onConfessionReactionWritten = onDocumentWritten(
  { document: "confessions/{id}/reactions/{uid}", region: REGION },
  async (event) => {
    const confessionRef = db.doc(`confessions/${event.params.id}`);
    const reactionsCol = confessionRef.collection("reactions");
    const counts = await Promise.all(
      REACTIONS.map(async (t) => (await reactionsCol.where("type", "==", t).count().get()).data().count),
    );
    const reactions: Record<string, number> = {};
    REACTIONS.forEach((t, i) => {
      reactions[t] = counts[i];
    });
    try {
      await confessionRef.update({ reactions });
    } catch {
      // Confession deleted in the meantime: nothing to update.
    }
  },
);
