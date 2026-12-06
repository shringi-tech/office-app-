/**
 * Account deletion: removes the caller's content, links and profile, then
 * the Auth user. Deletes run in batches or through recursiveDelete.
 */
import { logger } from "firebase-functions/v2";
import { onCall } from "firebase-functions/v2/https";
import { removeMemberInternal } from "./groups";
import {
  FieldValue,
  auth,
  callableOptions,
  db,
  deleteQuery,
  isNotFound,
  requireAuth,
  storage,
} from "./util";

async function deleteStoragePrefix(prefix: string): Promise<void> {
  try {
    await storage.bucket().deleteFiles({ prefix });
  } catch (err) {
    logger.warn("Storage clean-up failed", { prefix, error: (err as Error).message });
  }
}

async function deletePosts(uid: string): Promise<void> {
  for (;;) {
    const snap = await db.collection("posts").where("authorId", "==", uid).limit(100).get();
    if (snap.empty) break;
    // recursiveDelete removes likes, comments and reports under each post.
    for (const d of snap.docs) await db.recursiveDelete(d.ref);
    if (snap.size < 100) break;
  }
  await deleteStoragePrefix(`posts/${uid}/`);
}

async function deleteChats(uid: string): Promise<void> {
  for (;;) {
    const snap = await db.collection("chats").where("participants", "array-contains", uid).limit(50).get();
    if (snap.empty) break;
    for (const d of snap.docs) {
      await db.recursiveDelete(d.ref);
      await deleteStoragePrefix(`chats/${d.id}/`);
    }
    if (snap.size < 50) break;
  }
}

async function unlinkFriends(uid: string, friends: string[]): Promise<void> {
  for (const friend of friends) {
    const batch = db.batch();
    batch.set(db.doc(`users/${friend}`), { friends: FieldValue.arrayRemove(uid) }, { merge: true });
    const profile = db.doc(`public_profiles/${friend}`);
    if ((await profile.get()).exists) batch.update(profile, { friendCount: FieldValue.increment(-1) });
    await batch.commit();
  }
}

async function leaveAllGroups(uid: string): Promise<void> {
  const memberships = await db.collection(`users/${uid}/memberships`).get();
  for (const m of memberships.docs) {
    await removeMemberInternal(m.id, uid);
  }
  await deleteQuery(db.collectionGroup("joinRequests").where("uid", "==", uid));
}

async function deleteConfessions(uid: string): Promise<void> {
  const owners = await db.collection("confession_owners").where("uid", "==", uid).get();
  for (const o of owners.docs) {
    await db.recursiveDelete(db.doc(`confessions/${o.id}`));
    await o.ref.delete();
  }
}

export const deleteAccountData = onCall(
  callableOptions({ timeoutSeconds: 540, memory: "1GiB" }),
  async (req) => {
    const uid = requireAuth(req);
    const userSnap = await db.doc(`users/${uid}`).get();
    const friends = ((userSnap.get("friends") ?? []) as unknown[]).filter((f): f is string => typeof f === "string");

    await deletePosts(uid);
    // Comments the user wrote on other posts (counters follow via triggers).
    await deleteQuery(
      db.collectionGroup("comments").where("authorId", "==", uid).orderBy("createdAt", "desc"),
    );
    await deleteQuery(db.collectionGroup("likes").where("uid", "==", uid).orderBy("createdAt", "desc"));
    await deleteChats(uid);
    await unlinkFriends(uid, friends);
    await deleteQuery(db.collection("friend_requests").where("from", "==", uid));
    await deleteQuery(db.collection("friend_requests").where("to", "==", uid));
    await leaveAllGroups(uid);
    await deleteConfessions(uid);
    await deleteQuery(db.collection("calls").where("callerId", "==", uid));
    await deleteQuery(db.collection("calls").where("calleeId", "==", uid));
    await db.recursiveDelete(db.doc(`notifications/${uid}`));
    await deleteQuery(db.collection("usernames").where("uid", "==", uid));
    await deleteStoragePrefix(`users/${uid}/`);

    const batch = db.batch();
    batch.delete(db.doc(`public_profiles/${uid}`));
    batch.delete(db.doc(`email_codes/${uid}`));
    await batch.commit();
    // Removes drafts, savedConfessions, memberships and groupInvites with it.
    await db.recursiveDelete(db.doc(`users/${uid}`));

    try {
      await auth.deleteUser(uid);
    } catch (err) {
      const code = (err as { code?: string }).code;
      if (code !== "auth/user-not-found" && !isNotFound(err)) throw err;
    }
    logger.info("Account data deleted", { uid });
    return { ok: true };
  },
);
