/**
 * Server-maintained counters for posts and profiles, post clean-up, and
 * the daily maintenance job.
 */
import { logger } from "firebase-functions/v2";
import { onDocumentCreated, onDocumentDeleted } from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { notify, titles } from "./notifications";
import {
  DAY_MS,
  FieldValue,
  REGION,
  Timestamp,
  db,
  deleteQuery,
  profileOf,
  storage,
  truncate,
  updateIfExists,
} from "./util";

export const onLikeCreated = onDocumentCreated(
  { document: "posts/{postId}/likes/{uid}", region: REGION },
  async (event) => {
    const { postId, uid } = event.params;
    const postRef = db.doc(`posts/${postId}`);
    await updateIfExists(postRef, { likeCount: FieldValue.increment(1) });
    const post = await postRef.get();
    const authorId = post.get("authorId");
    if (!post.exists || typeof authorId !== "string" || authorId === uid) return;
    const liker = await profileOf(uid);
    // Fixed id: one notification per liker and post, even after unlike and like.
    await notify(
      authorId,
      "like",
      titles.like(),
      `${liker.name} liked your post`,
      { postId, userId: uid },
      `like_${postId}_${uid}`,
    );
  },
);

export const onLikeDeleted = onDocumentDeleted(
  { document: "posts/{postId}/likes/{uid}", region: REGION },
  async (event) => {
    await updateIfExists(db.doc(`posts/${event.params.postId}`), { likeCount: FieldValue.increment(-1) });
  },
);

export const onCommentCreated = onDocumentCreated(
  { document: "posts/{postId}/comments/{commentId}", region: REGION },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const { postId } = event.params;
    const postRef = db.doc(`posts/${postId}`);
    await updateIfExists(postRef, { commentCount: FieldValue.increment(1) });
    const post = await postRef.get();
    const authorId = post.get("authorId");
    const commenter = String(snap.get("authorId") ?? "");
    if (!post.exists || typeof authorId !== "string" || authorId === commenter) return;
    const name = String(snap.get("authorName") ?? "") || "Someone";
    await notify(authorId, "comment", titles.comment(), `${name}: ${truncate(String(snap.get("text") ?? ""), 80)}`, {
      postId,
      userId: commenter,
    });
  },
);

export const onCommentDeleted = onDocumentDeleted(
  { document: "posts/{postId}/comments/{commentId}", region: REGION },
  async (event) => {
    await updateIfExists(db.doc(`posts/${event.params.postId}`), { commentCount: FieldValue.increment(-1) });
  },
);

export const onPostCreated = onDocumentCreated(
  { document: "posts/{postId}", region: REGION },
  async (event) => {
    const authorId = event.data?.get("authorId");
    if (typeof authorId !== "string") return;
    await updateIfExists(db.doc(`public_profiles/${authorId}`), { postCount: FieldValue.increment(1) });
  },
);

/** Post deleted: adjust the author's count and remove media and subcollections. */
export const onPostDeleted = onDocumentDeleted(
  { document: "posts/{postId}", region: REGION },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const { postId } = event.params;
    const authorId = snap.get("authorId");
    if (typeof authorId === "string") {
      await updateIfExists(db.doc(`public_profiles/${authorId}`), { postCount: FieldValue.increment(-1) });
    }
    const mediaPath = snap.get("mediaPath");
    if (typeof mediaPath === "string" && mediaPath.startsWith("posts/")) {
      await storage.bucket().file(mediaPath).delete({ ignoreNotFound: true });
    }
    if (typeof authorId === "string") {
      await storage.bucket().deleteFiles({ prefix: `posts/${authorId}/${postId}/` }).catch(() => undefined);
    }
    await db.recursiveDelete(db.doc(`posts/${postId}`));
  },
);

/**
 * Daily maintenance: expired email codes, finished calls older than a day
 * and declined friend requests past the seven-day cooling-off period.
 */
export const dailyCleanup = onSchedule(
  { schedule: "every day 03:00", timeZone: "Asia/Kolkata", region: REGION, timeoutSeconds: 540 },
  async () => {
    const now = Date.now();
    const codes = await deleteQuery(
      db.collection("email_codes").where("expiresAt", "<", Timestamp.fromMillis(now - DAY_MS)),
    );
    const calls = await deleteQuery(
      db
        .collection("calls")
        .where("status", "in", ["ended", "missed", "declined"])
        .where("createdAt", "<", Timestamp.fromMillis(now - DAY_MS)),
    );
    const requests = await deleteQuery(
      db
        .collection("friend_requests")
        .where("status", "==", "declined")
        .where("respondedAt", "<", Timestamp.fromMillis(now - 7 * DAY_MS)),
    );
    const limits = await deleteQuery(
      db.collection("rate_limits").where("windowStart", "<", Timestamp.fromMillis(now - 2 * DAY_MS)),
    );
    logger.info("Daily cleanup finished", { codes, calls, requests, limits });
  },
);
