/**
 * Voice and video calls: ring the callee, mark unanswered calls as missed
 * and issue short-lived Agora RTC tokens.
 */
import { RtcRole, RtcTokenBuilder } from "agora-token";
import { logger } from "firebase-functions/v2";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { notify, titles } from "./notifications";
import {
  AGORA_APP_CERTIFICATE,
  AGORA_APP_ID,
  REGION,
  Timestamp,
  callableOptions,
  db,
  payload,
  reqId,
  requireVerified,
  serverTime,
  sha256Hex,
} from "./util";

const RING_TIMEOUT_MS = 45_000;
const TOKEN_TTL_SECONDS = 3600;

/** Stable Agora uid (1 to 2^31 - 1) derived from the Firebase uid. */
export function agoraUidFor(uid: string): number {
  const n = parseInt(sha256Hex(uid).slice(0, 8), 16);
  return (n % 2147483646) + 1;
}

export const onCallCreated = onDocumentCreated(
  { document: "calls/{callId}", region: REGION },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const { callId } = event.params;
    const callerId = String(snap.get("callerId") ?? "");
    const calleeId = String(snap.get("calleeId") ?? "");
    if (snap.get("status") !== "ringing" || !callerId || !calleeId) return;

    // Calls are only between friends who have not blocked each other.
    const callee = await db.doc(`users/${calleeId}`).get();
    const friends = (callee.get("friends") ?? []) as string[];
    const blocked = (callee.get("blockedUsers") ?? []) as string[];
    if (!friends.includes(callerId) || blocked.includes(callerId)) {
      await snap.ref.update({ status: "ended", updatedAt: serverTime() });
      return;
    }

    const name = String(snap.get("callerName") ?? "") || "Someone";
    const kind = snap.get("isVideo") === true ? "video" : "voice";
    await notify(calleeId, "call", titles.call(name), `Incoming ${kind} call`, {
      callId,
      chatId: String(snap.get("chatId") ?? ""),
      userId: callerId,
    });
  },
);

/** Every minute: calls still ringing after 45 seconds become missed. */
export const markMissedCalls = onSchedule(
  { schedule: "every 1 minutes", region: REGION, timeoutSeconds: 120 },
  async () => {
    const cutoff = Timestamp.fromMillis(Date.now() - RING_TIMEOUT_MS);
    const stale = await db
      .collection("calls")
      .where("status", "==", "ringing")
      .where("createdAt", "<", cutoff)
      .limit(200)
      .get();

    for (const doc of stale.docs) {
      const changed = await db.runTransaction(async (tx) => {
        const fresh = await tx.get(doc.ref);
        if (fresh.get("status") !== "ringing") return false;
        tx.update(doc.ref, { status: "missed", updatedAt: serverTime() });
        const chatId = fresh.get("chatId");
        if (typeof chatId === "string" && chatId) {
          const kind = fresh.get("isVideo") === true ? "video" : "voice";
          tx.set(db.collection(`chats/${chatId}/messages`).doc(), {
            senderId: fresh.get("callerId"),
            type: "call",
            text: `Missed ${kind} call`,
            imageUrl: "",
            seen: false,
            createdAt: serverTime(),
          });
        }
        return true;
      });
      if (!changed) continue;
      const name = String(doc.get("callerName") ?? "") || "Someone";
      await notify(String(doc.get("calleeId")), "missed_call", titles.missedCall(name), "Tap to call back", {
        callId: doc.id,
        chatId: String(doc.get("chatId") ?? ""),
        userId: String(doc.get("callerId") ?? ""),
      });
    }
    if (!stale.empty) logger.info("Marked missed calls", { count: stale.size });
  },
);

export const issueCallToken = onCall(
  callableOptions({ secrets: [AGORA_APP_ID, AGORA_APP_CERTIFICATE] }),
  async (req) => {
    const uid = await requireVerified(req);
    const callId = reqId(payload(req), "callId");
    const call = await db.doc(`calls/${callId}`).get();
    if (!call.exists) throw new HttpsError("not-found", "Call not found.");
    if (call.get("callerId") !== uid && call.get("calleeId") !== uid) {
      throw new HttpsError("permission-denied", "You are not part of this call.");
    }
    const status = call.get("status");
    if (status !== "ringing" && status !== "accepted") {
      throw new HttpsError("failed-precondition", "This call has already ended.");
    }
    const channel = String(call.get("channel") ?? "");
    if (!channel || channel.length > 63) throw new HttpsError("failed-precondition", "Invalid call channel.");

    const appId = AGORA_APP_ID.value();
    const cert = AGORA_APP_CERTIFICATE.value();
    if (!appId || !cert) throw new HttpsError("failed-precondition", "Calling is not configured.");

    const agoraUid = agoraUidFor(uid);
    const token = RtcTokenBuilder.buildTokenWithUid(
      appId,
      cert,
      channel,
      agoraUid,
      RtcRole.PUBLISHER,
      TOKEN_TTL_SECONDS,
      TOKEN_TTL_SECONDS,
    );
    return { appId, token, channel, uid: agoraUid };
  },
);
