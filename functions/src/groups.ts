/**
 * Groups. Every membership change goes through these callables, which
 * enforce roles (owner, admin, member) and consent (invites must be
 * accepted, closed groups need approval).
 */
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { Transaction } from "firebase-admin/firestore";
import { notify, notifyMany, titles } from "./notifications";
import {
  FieldValue,
  REGION,
  callableOptions,
  db,
  deleteQuery,
  optBool,
  payload,
  profileOf,
  reqBool,
  reqEnum,
  reqId,
  reqString,
  requireVerified,
  serverTime,
  truncate,
} from "./util";

const GROUP_TYPES = ["College", "School", "Office/Company"] as const;
type Role = "owner" | "admin" | "member";

const groupRef = (groupId: string) => db.doc(`groups/${groupId}`);
const memberRef = (groupId: string, uid: string) => db.doc(`groups/${groupId}/members/${uid}`);
const membershipRef = (uid: string, groupId: string) => db.doc(`users/${uid}/memberships/${groupId}`);
const inviteRef = (uid: string, groupId: string) => db.doc(`users/${uid}/groupInvites/${groupId}`);
const joinRequestRef = (groupId: string, uid: string) => db.doc(`groups/${groupId}/joinRequests/${uid}`);

/** Returns the caller's role in the group, or throws. */
async function roleOf(groupId: string, uid: string, tx?: Transaction): Promise<Role | null> {
  const snap = tx ? await tx.get(memberRef(groupId, uid)) : await memberRef(groupId, uid).get();
  return snap.exists ? (snap.get("role") as Role) : null;
}

async function requireRole(groupId: string, uid: string, allowed: Role[]): Promise<Role> {
  const role = await roleOf(groupId, uid);
  if (!role || !allowed.includes(role)) {
    throw new HttpsError("permission-denied", "You do not have permission to do this in this group.");
  }
  return role;
}

/**
 * Adds a member inside a transaction. All reads must already have been
 * done by the caller. Clears any pending invite or join request.
 */
function addMemberTx(
  tx: Transaction,
  groupId: string,
  group: FirebaseFirestore.DocumentData,
  uid: string,
  role: Role,
  profile: { name: string; avatar: string },
): void {
  tx.set(memberRef(groupId, uid), { uid, role, name: profile.name, avatar: profile.avatar, joinedAt: serverTime() });
  tx.set(membershipRef(uid, groupId), {
    groupId,
    name: group.name,
    type: group.type,
    role,
    joinedAt: serverTime(),
  });
  tx.delete(inviteRef(uid, groupId));
  tx.delete(joinRequestRef(groupId, uid));
  tx.update(groupRef(groupId), { memberCount: FieldValue.increment(1) });
}

async function adminsOf(groupId: string): Promise<string[]> {
  const snap = await db
    .collection(`groups/${groupId}/members`)
    .where("role", "in", ["owner", "admin"])
    .get();
  return snap.docs.map((d) => d.id);
}

async function allMembers(groupId: string): Promise<string[]> {
  const snap = await db.collection(`groups/${groupId}/members`).select().get();
  return snap.docs.map((d) => d.id);
}

/** Deletes a group with all subcollections, memberships and invites. */
export async function deleteGroupFully(groupId: string): Promise<void> {
  const members = await allMembers(groupId);
  const batch = db.batch();
  members.forEach((uid) => batch.delete(membershipRef(uid, groupId)));
  await batch.commit();
  await deleteQuery(db.collectionGroup("groupInvites").where("groupId", "==", groupId));
  await db.recursiveDelete(groupRef(groupId));
}

/**
 * Removes a member (used by leave, remove and account deletion). When the
 * owner leaves, ownership passes to the oldest admin, otherwise the oldest
 * member; an empty group is deleted.
 */
export async function removeMemberInternal(groupId: string, uid: string): Promise<void> {
  const deleteGroup = await db.runTransaction(async (tx) => {
    const g = await tx.get(groupRef(groupId));
    const m = await tx.get(memberRef(groupId, uid));
    if (!g.exists || !m.exists) {
      tx.delete(membershipRef(uid, groupId));
      return false;
    }
    if (m.get("role") === "owner") {
      const admins = await tx.get(
        db.collection(`groups/${groupId}/members`).where("role", "==", "admin").orderBy("joinedAt").limit(1),
      );
      const others = admins.empty ?
        await tx.get(db.collection(`groups/${groupId}/members`).orderBy("joinedAt").limit(2)) :
        admins;
      const successor = others.docs.map((d) => d.id).find((id) => id !== uid);
      if (!successor) return true;
      tx.update(memberRef(groupId, successor), { role: "owner" });
      tx.update(membershipRef(successor, groupId), { role: "owner" });
      tx.update(groupRef(groupId), { ownerId: successor });
    }
    tx.delete(memberRef(groupId, uid));
    tx.delete(membershipRef(uid, groupId));
    tx.update(groupRef(groupId), { memberCount: FieldValue.increment(-1) });
    return false;
  });
  if (deleteGroup) await deleteGroupFully(groupId);
}

export const createGroup = onCall(callableOptions(), async (req) => {
  const uid = await requireVerified(req);
  const data = payload(req);
  const name = reqString(data, "name", { min: 2, max: 60 });
  const type = reqEnum(data, "type", GROUP_TYPES);
  const isOpen = reqBool(data, "isOpen");
  const profile = await profileOf(uid);
  const ref = db.collection("groups").doc();
  const group = {
    name,
    nameLower: name.toLowerCase(),
    type,
    ownerId: uid,
    isOpen,
    membersCanPost: false,
    memberCount: 0,
    createdAt: serverTime(),
  };
  await db.runTransaction(async (tx) => {
    tx.set(ref, group);
    addMemberTx(tx, ref.id, group, uid, "owner", profile);
  });
  return { groupId: ref.id };
});

export const requestJoin = onCall(callableOptions(), async (req) => {
  const uid = await requireVerified(req);
  const groupId = reqId(payload(req), "groupId");
  const profile = await profileOf(uid);
  const result = await db.runTransaction(async (tx) => {
    const g = await tx.get(groupRef(groupId));
    if (!g.exists) throw new HttpsError("not-found", "Group not found.");
    if (await roleOf(groupId, uid, tx)) return { status: "joined" as const, group: g.data(), notifyAdmins: false };
    if (g.get("isOpen") === true) {
      addMemberTx(tx, groupId, g.data() ?? {}, uid, "member", profile);
      return { status: "joined" as const, group: g.data(), notifyAdmins: false };
    }
    const existing = await tx.get(joinRequestRef(groupId, uid));
    if (!existing.exists) {
      tx.set(joinRequestRef(groupId, uid), { uid, name: profile.name, avatar: profile.avatar, createdAt: serverTime() });
    }
    return { status: "requested" as const, group: g.data(), notifyAdmins: !existing.exists };
  });
  if (result.notifyAdmins) {
    const groupName = String(result.group?.name ?? "your group");
    await notifyMany(
      await adminsOf(groupId),
      "join_request",
      titles.joinRequest(groupName),
      `${profile.name} wants to join ${groupName}`,
      { groupId, userId: uid },
    );
  }
  return { status: result.status };
});

export const respondJoin = onCall(callableOptions(), async (req) => {
  const caller = await requireVerified(req);
  const data = payload(req);
  const groupId = reqId(data, "groupId");
  const uid = reqId(data, "uid");
  const approve = reqBool(data, "approve");
  await requireRole(groupId, caller, ["owner", "admin"]);
  const profile = await profileOf(uid);
  await db.runTransaction(async (tx) => {
    const g = await tx.get(groupRef(groupId));
    const jr = await tx.get(joinRequestRef(groupId, uid));
    if (!g.exists || !jr.exists) throw new HttpsError("not-found", "Join request not found.");
    const already = await roleOf(groupId, uid, tx);
    if (approve && !already) {
      addMemberTx(tx, groupId, g.data() ?? {}, uid, "member", profile);
    } else {
      tx.delete(joinRequestRef(groupId, uid));
    }
  });
  return { ok: true };
});

export const inviteToGroup = onCall(callableOptions(), async (req) => {
  const caller = await requireVerified(req);
  const data = payload(req);
  const groupId = reqId(data, "groupId");
  const uid = reqId(data, "uid");
  if (uid === caller) throw new HttpsError("invalid-argument", "You cannot invite yourself.");
  await requireRole(groupId, caller, ["owner", "admin"]);
  const [g, target, inviter] = await Promise.all([
    groupRef(groupId).get(),
    db.doc(`users/${uid}`).get(),
    profileOf(caller),
  ]);
  if (!g.exists) throw new HttpsError("not-found", "Group not found.");
  if (!target.exists) throw new HttpsError("not-found", "User not found.");
  const blocked = (target.get("blockedUsers") ?? []) as string[];
  if (blocked.includes(caller)) throw new HttpsError("permission-denied", "You cannot invite this user.");
  if (await roleOf(groupId, uid)) throw new HttpsError("already-exists", "This user is already a member.");
  const existing = await inviteRef(uid, groupId).get();
  if (existing.exists) return { ok: true };
  const groupName = String(g.get("name") ?? "");
  await inviteRef(uid, groupId).set({
    groupId,
    groupName,
    invitedBy: caller,
    invitedByName: inviter.name,
    createdAt: serverTime(),
  });
  await notify(uid, "group_invite", titles.groupInvite(), `${inviter.name} invited you to ${groupName}`, {
    groupId,
    userId: caller,
  });
  return { ok: true };
});

export const respondInvite = onCall(callableOptions(), async (req) => {
  const uid = await requireVerified(req);
  const data = payload(req);
  const groupId = reqId(data, "groupId");
  const accept = reqBool(data, "accept");
  const profile = await profileOf(uid);
  const groupGone = await db.runTransaction(async (tx) => {
    const inv = await tx.get(inviteRef(uid, groupId));
    if (!inv.exists) throw new HttpsError("not-found", "Invitation not found.");
    const g = await tx.get(groupRef(groupId));
    const already = await roleOf(groupId, uid, tx);
    if (accept && g.exists && !already) {
      addMemberTx(tx, groupId, g.data() ?? {}, uid, "member", profile);
    } else {
      tx.delete(inviteRef(uid, groupId));
    }
    return accept && !g.exists;
  });
  if (groupGone) throw new HttpsError("not-found", "This group no longer exists.");
  return { ok: true };
});

export const leaveGroup = onCall(callableOptions(), async (req) => {
  const uid = await requireVerified(req);
  const groupId = reqId(payload(req), "groupId");
  const role = await roleOf(groupId, uid);
  if (!role) throw new HttpsError("failed-precondition", "You are not a member.");
  if (role === "owner") {
    throw new HttpsError("failed-precondition", "Transfer ownership or delete the group first.");
  }
  await removeMemberInternal(groupId, uid);
  return { ok: true };
});

export const transferOwnership = onCall(callableOptions(), async (req) => {
  const caller = await requireVerified(req);
  const data = payload(req);
  const groupId = reqId(data, "groupId");
  const uid = reqId(data, "uid");
  if (uid === caller) throw new HttpsError("invalid-argument", "You already own this group.");
  const groupName = await db.runTransaction(async (tx) => {
    const g = await tx.get(groupRef(groupId));
    if (!g.exists) throw new HttpsError("not-found", "Group not found.");
    const callerRole = await roleOf(groupId, caller, tx);
    if (callerRole !== "owner" || g.get("ownerId") !== caller) {
      throw new HttpsError("permission-denied", "Only the owner can transfer ownership.");
    }
    if (!(await roleOf(groupId, uid, tx))) throw new HttpsError("not-found", "This user is not a member.");
    tx.update(memberRef(groupId, uid), { role: "owner" });
    tx.update(memberRef(groupId, caller), { role: "admin" });
    tx.update(groupRef(groupId), { ownerId: uid });
    tx.set(membershipRef(uid, groupId), { role: "owner" }, { merge: true });
    tx.set(membershipRef(caller, groupId), { role: "admin" }, { merge: true });
    return String(g.get("name") ?? "your group");
  });
  const from = await profileOf(caller);
  await notify(uid, "announcement", `You are now the owner of ${groupName}`,
    `${from.name} made you the owner of ${groupName}`, { groupId, userId: caller });
  return { ok: true };
});

export const setMemberRole = onCall(callableOptions(), async (req) => {
  const caller = await requireVerified(req);
  const data = payload(req);
  const groupId = reqId(data, "groupId");
  const uid = reqId(data, "uid");
  const role = reqEnum(data, "role", ["admin", "member"] as const);
  await requireRole(groupId, caller, ["owner"]);
  const current = await roleOf(groupId, uid);
  if (!current) throw new HttpsError("not-found", "This user is not a member.");
  if (current === "owner") throw new HttpsError("failed-precondition", "The owner's role cannot be changed.");
  const batch = db.batch();
  batch.update(memberRef(groupId, uid), { role });
  batch.set(membershipRef(uid, groupId), { role }, { merge: true });
  await batch.commit();
  return { ok: true };
});

export const removeMember = onCall(callableOptions(), async (req) => {
  const caller = await requireVerified(req);
  const data = payload(req);
  const groupId = reqId(data, "groupId");
  const uid = reqId(data, "uid");
  if (uid === caller) throw new HttpsError("invalid-argument", "Use leaveGroup to leave a group.");
  const callerRole = await requireRole(groupId, caller, ["owner", "admin"]);
  const target = await roleOf(groupId, uid);
  if (!target) throw new HttpsError("not-found", "This user is not a member.");
  if (target === "owner" || (callerRole === "admin" && target === "admin")) {
    throw new HttpsError("permission-denied", "You cannot remove this member.");
  }
  await removeMemberInternal(groupId, uid);
  return { ok: true };
});

export const deleteGroup = onCall(callableOptions({ timeoutSeconds: 300 }), async (req) => {
  const caller = await requireVerified(req);
  const groupId = reqId(payload(req), "groupId");
  await requireRole(groupId, caller, ["owner"]);
  await deleteGroupFully(groupId);
  return { ok: true };
});

export const updateGroupSettings = onCall(callableOptions(), async (req) => {
  const caller = await requireVerified(req);
  const data = payload(req);
  const groupId = reqId(data, "groupId");
  const isOpen = optBool(data, "isOpen");
  const membersCanPost = optBool(data, "membersCanPost");
  await requireRole(groupId, caller, ["owner", "admin"]);
  const update: Record<string, boolean> = {};
  if (isOpen !== undefined) update.isOpen = isOpen;
  if (membersCanPost !== undefined) update.membersCanPost = membersCanPost;
  if (Object.keys(update).length === 0) throw new HttpsError("invalid-argument", "Nothing to update.");
  await groupRef(groupId).update(update);
  return { ok: true };
});

/** One vote per uid (enforced by rules); this keeps the aggregates. */
export const onPollVote = onDocumentCreated(
  { document: "groups/{groupId}/polls/{pollId}/votes/{uid}", region: REGION },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const { groupId, pollId } = event.params;
    const pollRef = db.doc(`groups/${groupId}/polls/${pollId}`);
    await db.runTransaction(async (tx) => {
      const poll = await tx.get(pollRef);
      const option = snap.get("option");
      const options = (poll.get("options") ?? []) as unknown[];
      if (!poll.exists || typeof option !== "number" || !Number.isInteger(option) || option < 0 || option >= options.length) {
        tx.delete(snap.ref);
        return;
      }
      tx.update(pollRef, {
        [`voteCounts.${option}`]: FieldValue.increment(1),
        totalVotes: FieldValue.increment(1),
      });
    });
  },
);

export const onAnnouncementCreated = onDocumentCreated(
  { document: "groups/{groupId}/announcements/{id}", region: REGION },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const { groupId } = event.params;
    const author = snap.get("authorId");
    const members = (await allMembers(groupId)).filter((u) => u !== author);
    const title = String(snap.get("title") ?? "");
    const body = title || truncate(String(snap.get("content") ?? ""), 120);
    await notifyMany(members, "announcement", titles.announcement(), body, { groupId });
  },
);

export const onPollCreated = onDocumentCreated(
  { document: "groups/{groupId}/polls/{pollId}", region: REGION },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const { groupId } = event.params;
    const creator = snap.get("creatorId");
    const members = (await allMembers(groupId)).filter((u) => u !== creator);
    const body = truncate(String(snap.get("question") ?? "New poll"), 120);
    await notifyMany(members, "poll", titles.poll(), body, { groupId });
  },
);
