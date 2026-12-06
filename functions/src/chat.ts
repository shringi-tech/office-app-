/**
 * Chat message trigger: keeps the chat summary and unread counters, and
 * notifies the other participant.
 */
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { notify, titles } from "./notifications";
import { FieldValue, REGION, db, profileOf, truncate } from "./util";

function preview(type: string, text: string): string {
  switch (type) {
  case "image":
    return "Photo";
  case "call":
    return text || "Call";
  default:
    return truncate(text, 100);
  }
}

export const onMessageCreated = onDocumentCreated(
  { document: "chats/{chatId}/messages/{messageId}", region: REGION },
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const { chatId } = event.params;
    const senderId = String(snap.get("senderId") ?? "");
    const type = String(snap.get("type") ?? "text");
    const text = typeof snap.get("text") === "string" ? (snap.get("text") as string) : "";

    // The hidden system message written when a chat is created is not news.
    if (type === "system" || senderId === "system") return;

    const chatRef = db.doc(`chats/${chatId}`);
    const chat = await chatRef.get();
    const participants = (chat.get("participants") ?? []) as string[];
    if (!chat.exists || !participants.includes(senderId)) {
      await snap.ref.delete();
      return;
    }
    const other = participants.find((p) => p !== senderId);
    if (!other) return;

    const otherUser = await db.doc(`users/${other}`).get();
    const blocked = (otherUser.get("blockedUsers") ?? []) as string[];
    if (blocked.includes(senderId)) {
      // Rules already stop this; this is a safety net.
      await snap.ref.delete();
      return;
    }

    await chatRef.update({
      lastMessage: preview(type, text),
      lastMessageAt: snap.get("createdAt") ?? FieldValue.serverTimestamp(),
      lastSenderId: senderId,
      [`unread.${other}`]: FieldValue.increment(1),
    });

    // Call records are written by the server with their own notifications.
    if (type === "call") return;

    const sender = await profileOf(senderId);
    await notify(other, "message", titles.message(sender.name), preview(type, text), {
      chatId,
      userId: senderId,
    });
  },
);
