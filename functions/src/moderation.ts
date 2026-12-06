/**
 * Content moderation: whole-word screening, self-harm and threat
 * detection, and the five-distinct-reports rule for posts and confessions.
 */
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { logger } from "firebase-functions/v2";
import { DocumentReference } from "firebase-admin/firestore";
import { REGION, db, serverTime } from "./util";

/** Maintained word list. Single words match on word boundaries only. */
export const BLOCKED_WORDS = ["kill", "hate", "trash", "scam", "leak"];
export const BLOCKED_PHRASES = ["stupid manager"];

function wordRegex(items: string[]): RegExp {
  const body = items.map((w) => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/\s+/g, "\\s+")).join("|");
  return new RegExp(`(?<![\\p{L}\\p{N}])(?:${body})(?![\\p{L}\\p{N}])`, "iu");
}

const BLOCKED_RE = wordRegex([...BLOCKED_WORDS, ...BLOCKED_PHRASES]);

/** True when text contains a blocked word or phrase as a whole word. */
export function violatesWordList(text: string): boolean {
  return BLOCKED_RE.test(text);
}

const URGENT_RE = new RegExp(
  [
    "kill\\s+myself",
    "killing\\s+myself",
    "end\\s+my\\s+life",
    "end\\s+it\\s+all",
    "take\\s+my\\s+(own\\s+)?life",
    "want\\s+to\\s+die",
    "wanna\\s+die",
    "suicid(e|al)",
    "self[\\s-]?harm",
    "hurt\\s+myself",
    "cut\\s+myself",
    "no\\s+reason\\s+to\\s+live",
    "mar\\s+jaun",
    "mar\\s+jaunga",
    "(i\\s*('?m|\\s+am)\\s+going\\s+to|i\\s+will|i'll|gonna)\\s+(kill|shoot|stab|attack|hurt|murder)\\s+(him|her|them|you|my|the|everyone)",
    "bomb\\s+the\\s+office",
    "shoot\\s+up",
  ].join("|"),
  "i",
);

/** True when text suggests self-harm or a threat of violence. */
export function isUrgent(text: string): boolean {
  return URGENT_RE.test(text);
}

const REPORT_THRESHOLD = 5;

/**
 * Recounts distinct reports (one document per reporter uid) and, at the
 * threshold, hides the target and queues it in `reports`.
 */
async function handleReport(
  targetType: "post" | "confession",
  targetId: string,
  targetRef: DocumentReference,
): Promise<void> {
  const agg = await targetRef.collection("reports").count().get();
  const count = agg.data().count;
  const target = await targetRef.get();
  if (!target.exists) return;
  const update: Record<string, unknown> = { reportCount: count };
  const batch = db.batch();
  if (count >= REPORT_THRESHOLD) {
    update.hidden = true;
    const queueRef = db.doc(`reports/${targetType}_${targetId}`);
    const queued = await queueRef.get();
    if (queued.exists) {
      batch.update(queueRef, { count });
    } else {
      batch.set(queueRef, { targetType, targetId, count, status: "open", createdAt: serverTime() });
    }
  }
  batch.update(targetRef, update);
  await batch.commit();
}

export const onPostReported = onDocumentCreated(
  { document: "posts/{postId}/reports/{uid}", region: REGION },
  async (event) => {
    const { postId } = event.params;
    await handleReport("post", postId, db.doc(`posts/${postId}`));
  },
);

export const onConfessionReported = onDocumentCreated(
  { document: "confessions/{id}/reports/{uid}", region: REGION },
  async (event) => {
    const { id } = event.params;
    await handleReport("confession", id, db.doc(`confessions/${id}`));
  },
);

/**
 * Second line of defence (PRD moderateConfession). Confessions are only
 * written by createConfession, which already screens, so this hides any
 * document that still breaks the word list.
 */
export const moderateConfession = onDocumentCreated(
  { document: "confessions/{id}", region: REGION },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const text = snap.get("text");
    if (typeof text === "string" && violatesWordList(text) && snap.get("hidden") !== true) {
      logger.info("Hiding confession that breaks the word list", { id: event.params.id });
      await snap.ref.update({ hidden: true });
    }
  },
);
