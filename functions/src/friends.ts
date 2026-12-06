/**
 * Friend requests, friendships and blocking. Accepting a request updates
 * both friend lists, both counters and creates the chat in one transaction.
 */
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { Transaction } from "firebase-admin/firestore";
import { notify, titles } from "./notifications";
import {
  DAY_MS,
  FieldValue,
  Timestamp,
  callableOptions,
  chatIdFor,
  db,
  payload,
  profileOf,
  rateLimit,
  reqBool,
  reqId,
  reqString,
  requireVerified,
  serverTime,
} from "./util";

const COOLING_OFF_MS = 7 * DAY_MS;

const requestRef = (from: string, to: string) => db.doc(`friend_requests/${from}_${to}`);

function listOf(snap: FirebaseFirestore.DocumentSnapshot, field: string): string[] {
  const v = snap.get(field);
  return Array.isArray(v) ? (v.filter((x) => typeof x === "string") as string[]) : [];
}

/** True when the request was declined or ended inside the cooling-off window. */
function inCoolingOff(snap: FirebaseFirestore.DocumentSnapshot): boolean {
  if (!snap.exists || snap.get("status") !== "declined") return false;
  const at = (snap.get("respondedAt") as Timestamp | undefined)?.toMillis() ?? 0;
  return Date.now() - at < COOLING_OFF_MS;
}

export const sendFriendRequest = onCall(callableOptions(), async (req) => {
  const from = await requireVerified(req);
  const to = reqId(payload(req), "toUid");
  if (to === from) throw new HttpsError("invalid-argument", "You cannot send a request to yourself.");

  const [me, them, theirProfile, forward, reverse] = await Promise.all([
    db.doc(`users/${from}`).get(),
    db.doc(`users/${to}`).get(),
    db.doc(`public_profiles/${to}`).get(),
    requestRef(from, to).get(),
    requestRef(to, from).get(),
  ]);
  if (!them.exists || !theirProfile.exists) throw new HttpsError("not-found", "User not found.");
  if (listOf(me, "friends").includes(to)) throw new HttpsError("already-exists", "You are already friends.");
  if (listOf(me, "blockedUsers").includes(to) || listOf(them, "blockedUsers").includes(from)) {
    throw new HttpsError("permission-denied", "You cannot send a request to this user.");
  }
  if (forward.exists && forward.get("status") === "pending") return { requestId: forward.id };
  if (reverse.exists && reverse.get("status") === "pending") {
    throw new HttpsError("already-exists", "This user has already sent you a request. Check your requests.");
  }
  if (inCoolingOff(forward) || inCoolingOff(reverse)) {
    throw new HttpsError("failed-precondition", "Please wait seven days before sending another request.");
  }

  await rateLimit(`friend_req_${from}`, 50, DAY_MS);
  const profile = await profileOf(from);
  await forward.ref.set({
    from,
    to,
    fromName: profile.name,
    fromAvatar: profile.avatar,
    status: "pending",
    createdAt: serverTime(),
    respondedAt: null,
  });
  if (reverse.exists) await reverse.ref.delete();
  await notify(to, "friend_request", titles.friendRequest(), `${profile.name} sent you a friend request`, {
    requestId: forward.id,
    userId: from,
  });
  return { requestId: forward.id };
});

export const respondFriendRequest = onCall(callableOptions(), async (req) => {
  const uid = await requireVerified(req);
  const data = payload(req);
  const requestId = reqString(data, "requestId", { max: 260, pattern: /^[A-Za-z0-9_-]+$/ });
  const accept = reqBool(data, "accept");
  const ref = db.doc(`friend_requests/${requestId}`);

  const result = await db.runTransaction(async (tx) => {
    const r = await tx.get(ref);
    if (!r.exists) throw new HttpsError("not-found", "Friend request not found.");
    if (r.get("to") !== uid) throw new HttpsError("permission-denied", "This request is not addressed to you.");
    if (r.get("status") !== "pending") throw new HttpsError("failed-precondition", "This request was already answered.");
    const from = r.get("from") as string;
    if (!accept) {
      tx.update(ref, { status: "declined", respondedAt: serverTime() });
      return { from, chatId: null as string | null };
    }
    const chatId = chatIdFor(from, uid);
    const chatRef = db.doc(`chats/${chatId}`);
    const [meSnap, themSnap, chat] = await Promise.all([
      tx.get(db.doc(`users/${uid}`)),
      tx.get(db.doc(`users/${from}`)),
      tx.get(chatRef),
    ]);
    if (!themSnap.exists) throw new HttpsError("not-found", "This user no longer exists.");
    if (listOf(meSnap, "blockedUsers").includes(from) || listOf(themSnap, "blockedUsers").includes(uid)) {
      throw new HttpsError("permission-denied", "You cannot accept this request.");
    }
    tx.update(ref, { status: "accepted", respondedAt: serverTime() });
    if (!listOf(meSnap, "friends").includes(from)) {
      tx.set(meSnap.ref, { friends: FieldValue.arrayUnion(from) }, { merge: true });
      tx.update(db.doc(`public_profiles/${uid}`), { friendCount: FieldValue.increment(1) });
    }
    if (!listOf(themSnap, "friends").includes(uid)) {
      tx.set(themSnap.ref, { friends: FieldValue.arrayUnion(uid) }, { merge: true });
      tx.update(db.doc(`public_profiles/${from}`), { friendCount: FieldValue.increment(1) });
    }
    if (!chat.exists) {
      tx.set(chatRef, {
        participants: [from, uid].sort(),
        lastMessage: "",
        lastMessageAt: serverTime(),
        lastSenderId: "",
        unread: { [from]: 0, [uid]: 0 },
        createdAt: serverTime(),
      });
      // Hidden system message; the message trigger skips system messages.
      tx.set(chatRef.collection("messages").doc(), {
        senderId: "system",
        type: "system",
        text: "You are now friends. Say hello!",
        imageUrl: "",
        seen: true,
        createdAt: serverTime(),
      });
    }
    return { from, chatId };
  });

  if (result.chatId) {
    const me = await profileOf(uid);
    await notify(result.from, "friend_accept", titles.friendAccept(me.name), "You can now chat with each other", {
      chatId: result.chatId,
      requestId,
      userId: uid,
    });
    return { chatId: result.chatId };
  }
  return {};
});

/**
 * Ends a friendship (if any) and marks any request between the pair as
 * declined now, which starts the seven-day cooling-off period.
 */
async function unlink(tx: Transaction, a: string, b: string, alsoBlock: boolean): Promise<void> {
  const aRef = db.doc(`users/${a}`);
  const bRef = db.doc(`users/${b}`);
  const [aSnap, bSnap, ab, ba] = await Promise.all([
    tx.get(aRef),
    tx.get(bRef),
    tx.get(requestRef(a, b)),
    tx.get(requestRef(b, a)),
  ]);
  if (listOf(aSnap, "friends").includes(b)) {
    tx.update(aRef, { friends: FieldValue.arrayRemove(b) });
    tx.update(db.doc(`public_profiles/${a}`), { friendCount: FieldValue.increment(-1) });
  }
  if (bSnap.exists && listOf(bSnap, "friends").includes(a)) {
    tx.update(bRef, { friends: FieldValue.arrayRemove(a) });
    tx.update(db.doc(`public_profiles/${b}`), { friendCount: FieldValue.increment(-1) });
  }
  for (const r of [ab, ba]) {
    if (r.exists) tx.update(r.ref, { status: "declined", respondedAt: serverTime() });
  }
  if (alsoBlock) {
    tx.set(aRef, { blockedUsers: FieldValue.arrayUnion(b) }, { merge: true });
  }
}

export const removeFriend = onCall(callableOptions(), async (req) => {
  const uid = await requireVerified(req);
  const other = reqId(payload(req), "uid");
  if (other === uid) throw new HttpsError("invalid-argument", "You cannot unfriend yourself.");
  await db.runTransaction((tx) => unlink(tx, uid, other, false));
  return { ok: true };
});

export const blockUser = onCall(callableOptions(), async (req) => {
  const uid = await requireVerified(req);
  const other = reqId(payload(req), "uid");
  if (other === uid) throw new HttpsError("invalid-argument", "You cannot block yourself.");
  await db.runTransaction((tx) => unlink(tx, uid, other, true));
  return { ok: true };
});
