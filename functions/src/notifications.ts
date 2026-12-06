/**
 * Single notification path. Functions write `notifications/{uid}/items`,
 * and the trigger below delivers the push message when the recipient's
 * settings allow it.
 */
import { logger } from "firebase-functions/v2";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { MulticastMessage } from "firebase-admin/messaging";
import { FieldValue, REGION, db, messaging, serverTime } from "./util";

export type NotificationType =
  | "like"
  | "comment"
  | "group_invite"
  | "join_request"
  | "announcement"
  | "poll"
  | "message"
  | "friend_request"
  | "friend_accept"
  | "call"
  | "missed_call";

export interface NotificationData {
  postId?: string;
  groupId?: string;
  chatId?: string;
  requestId?: string;
  callId?: string;
  userId?: string;
}

/** Titles from Appendix A of the contract, plus the extra types. */
export const titles = {
  like: (): string => "Someone liked your post",
  comment: (): string => "New comment on your post",
  groupInvite: (): string => "New group invitation",
  announcement: (): string => "Your boss has spoken",
  poll: (): string => "Your team wants your opinion",
  message: (name: string): string => `${name} slid into your messages`,
  friendRequest: (): string => "Someone wants to connect",
  friendAccept: (name: string): string => `${name} accepted your friend request`,
  call: (name: string): string => `${name} is calling you`,
  missedCall: (name: string): string => `Missed call from ${name}`,
  joinRequest: (group: string): string => `New request to join ${group}`,
};

/** Settings switch that governs each notification type. */
const CATEGORY: Record<NotificationType, "likes" | "groups" | "messages" | "friends" | "calls"> = {
  like: "likes",
  comment: "likes",
  group_invite: "groups",
  join_request: "groups",
  announcement: "groups",
  poll: "groups",
  message: "messages",
  friend_request: "friends",
  friend_accept: "friends",
  call: "calls",
  missed_call: "calls",
};

/**
 * Writes one notification. When `dedupeId` is given the document id is
 * fixed, so a repeated event (for example like, unlike, like) does not
 * create a second notification.
 */
export async function notify(
  uid: string,
  type: NotificationType,
  title: string,
  body: string,
  data: NotificationData = {},
  dedupeId?: string,
): Promise<void> {
  const items = db.collection("notifications").doc(uid).collection("items");
  const clean: Record<string, string> = {};
  for (const [k, v] of Object.entries(data)) {
    if (typeof v === "string" && v) clean[k] = v;
  }
  const doc = { type, title, body, data: clean, read: false, createdAt: serverTime() };
  if (!dedupeId) {
    await items.add(doc);
    return;
  }
  try {
    await items.doc(dedupeId).create(doc);
  } catch (err) {
    const code = (err as { code?: unknown }).code;
    if (code !== 6 && code !== "already-exists") throw err;
  }
}

/** Notifies many users with the same content, in batches. */
export async function notifyMany(
  uids: string[],
  type: NotificationType,
  title: string,
  body: string,
  data: NotificationData = {},
): Promise<void> {
  const clean: Record<string, string> = {};
  for (const [k, v] of Object.entries(data)) {
    if (typeof v === "string" && v) clean[k] = v;
  }
  for (let i = 0; i < uids.length; i += 400) {
    const batch = db.batch();
    for (const uid of uids.slice(i, i + 400)) {
      const ref = db.collection("notifications").doc(uid).collection("items").doc();
      batch.set(ref, { type, title, body, data: clean, read: false, createdAt: serverTime() });
    }
    await batch.commit();
  }
}

const INVALID_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
  "messaging/invalid-argument",
]);

/** Sends the push message for a newly written notification. */
export const onNotificationCreated = onDocumentCreated(
  { document: "notifications/{uid}/items/{itemId}", region: REGION },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const uid = event.params.uid;
    const n = snap.data();
    const type = n.type as NotificationType;

    const user = await db.doc(`users/${uid}`).get();
    if (!user.exists) return;
    const settings = (user.get("settings") ?? {}) as {
      pushEnabled?: boolean;
      pushCategories?: Record<string, boolean>;
    };
    if (settings.pushEnabled === false) return;
    const cat = CATEGORY[type];
    if (cat && settings.pushCategories?.[cat] === false) return;

    const tokens = ((user.get("fcmTokens") ?? []) as unknown[]).filter(
      (t): t is string => typeof t === "string" && t.length > 0,
    );
    if (tokens.length === 0) return;

    const data: Record<string, string> = {
      type: String(type ?? ""),
      notificationId: event.params.itemId,
      title: String(n.title ?? ""),
      body: String(n.body ?? ""),
    };
    for (const [k, v] of Object.entries((n.data ?? {}) as Record<string, unknown>)) {
      if (typeof v === "string") data[k] = v;
    }

    const isCall = type === "call";
    const base: Omit<MulticastMessage, "tokens"> = isCall
      ? {
        // High-priority data message so the client can show the incoming call screen.
        data,
        android: { priority: "high", ttl: 45_000 },
        apns: {
          headers: { "apns-priority": "10", "apns-expiration": String(Math.floor(Date.now() / 1000) + 45) },
          payload: { aps: { contentAvailable: true, sound: "default", alert: { title: data.title, body: data.body } } },
        },
      }
      : {
        notification: { title: data.title, body: data.body },
        data,
        android: { priority: "high", notification: { clickAction: "FLUTTER_NOTIFICATION_CLICK" } },
        apns: { payload: { aps: { sound: "default" } } },
      };

    const invalid: string[] = [];
    for (let i = 0; i < tokens.length; i += 500) {
      const batch = tokens.slice(i, i + 500);
      const res = await messaging.sendEachForMulticast({ ...base, tokens: batch });
      res.responses.forEach((r, idx) => {
        if (!r.success && r.error && INVALID_TOKEN_CODES.has(r.error.code)) {
          invalid.push(batch[idx]);
        }
      });
    }
    if (invalid.length > 0) {
      await user.ref.update({ fcmTokens: FieldValue.arrayRemove(...invalid) });
      logger.info("Pruned invalid FCM tokens", { uid, count: invalid.length });
    }
  },
);
