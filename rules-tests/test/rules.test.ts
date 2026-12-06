/**
 * Firestore security rules tests. Run with `npm test` from rules-tests/,
 * which starts the Firestore emulator and runs this file against
 * ../firestore.rules.
 */
import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, it } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
} from "firebase/firestore";

const ALICE = "alice";
const BOB = "bob";
const CAROL = "carol";
const GROUP = "g1";
const POLL = "p1";
const CHAT = [ALICE, BOB].sort().join("_");

let env: RulesTestEnvironment;

// Verified users: the email_verified token claim stands in for a Google account.
const verified = { email_verified: true };

function asUser(uid: string, claims: Record<string, unknown> = verified) {
  return env.authenticatedContext(uid, claims).firestore();
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-office-lafada",
    firestore: {
      rules: readFileSync(new URL("../../firestore.rules", import.meta.url), "utf8"),
      host: "127.0.0.1",
      port: 8080,
    },
  });
});

after(async () => {
  await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const uid of [ALICE, BOB, CAROL]) {
      await setDoc(doc(db, `users/${uid}`), {
        uid,
        email: `${uid}@example.com`,
        age: 25,
        friends: uid === CAROL ? [] : [uid === ALICE ? BOB : ALICE],
        blockedUsers: [],
        emailVerified: true,
      });
    }
    await setDoc(doc(db, `chats/${CHAT}`), {
      participants: [ALICE, BOB].sort(),
      unread: { [ALICE]: 0, [BOB]: 2 },
      lastMessage: "",
    });
    await setDoc(doc(db, `groups/${GROUP}`), { name: "Team", ownerId: ALICE, membersCanPost: false });
    await setDoc(doc(db, `groups/${GROUP}/members/${ALICE}`), { uid: ALICE, role: "owner" });
    await setDoc(doc(db, `groups/${GROUP}/members/${BOB}`), { uid: BOB, role: "member" });
    await setDoc(doc(db, `groups/${GROUP}/polls/${POLL}`), {
      question: "Tea or coffee?",
      options: ["Tea", "Coffee"],
      voteCounts: {},
      totalVotes: 0,
    });
    await setDoc(doc(db, "confessions/c1"), { text: "hello", hidden: false, posterKey: "k" });
    await setDoc(doc(db, "confession_owners/c1"), { uid: ALICE, savedToActivity: false });
    await setDoc(doc(db, "email_codes/alice"), { hash: "x" });
    await setDoc(doc(db, "usernames/alice_1"), { uid: ALICE });
  });
});

describe("unsigned access", () => {
  it("denies reading a private user document", async () => {
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), `users/${ALICE}`)));
  });
  it("denies reading a confession", async () => {
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "confessions/c1")));
  });
  it("denies reading a chat", async () => {
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), `chats/${CHAT}`)));
  });
  it("allows a single username availability check", async () => {
    await assertSucceeds(getDoc(doc(env.unauthenticatedContext().firestore(), "usernames/alice_1")));
  });
});

describe("private data", () => {
  it("denies reading another user's private document", async () => {
    await assertFails(getDoc(doc(asUser(BOB), `users/${ALICE}`)));
  });
  it("allows reading your own private document", async () => {
    await assertSucceeds(getDoc(doc(asUser(ALICE), `users/${ALICE}`)));
  });
  it("denies writing emailVerified or friends yourself", async () => {
    await assertFails(updateDoc(doc(asUser(CAROL, {}), `users/${CAROL}`), { emailVerified: true }));
    await assertFails(updateDoc(doc(asUser(CAROL), `users/${CAROL}`), { friends: [ALICE] }));
  });
  it("denies reading email codes", async () => {
    await assertFails(getDoc(doc(asUser(ALICE), "email_codes/alice")));
  });
});

describe("chats", () => {
  it("denies reading a chat you are not in", async () => {
    await assertFails(getDoc(doc(asUser(CAROL), `chats/${CHAT}`)));
  });
  it("denies reading messages of a chat you are not in", async () => {
    await assertFails(getDoc(doc(asUser(CAROL), `chats/${CHAT}/messages/m1`)));
  });
  it("allows a participant to read the chat", async () => {
    await assertSucceeds(getDoc(doc(asUser(ALICE), `chats/${CHAT}`)));
  });
  it("denies setting the other participant's unread counter", async () => {
    await assertFails(updateDoc(doc(asUser(ALICE), `chats/${CHAT}`), { [`unread.${BOB}`]: 0 }));
  });
  it("denies a message with a forged sender", async () => {
    await assertFails(
      setDoc(doc(asUser(ALICE), `chats/${CHAT}/messages/m2`), {
        senderId: BOB,
        type: "text",
        text: "hi",
        seen: false,
        createdAt: serverTimestamp(),
      }),
    );
  });
});

describe("notifications", () => {
  it("denies a client creating a notification", async () => {
    await assertFails(
      setDoc(doc(asUser(ALICE), `notifications/${BOB}/items/n1`), {
        type: "like",
        title: "x",
        body: "y",
        data: {},
        read: false,
        createdAt: serverTimestamp(),
      }),
    );
  });
  it("denies creating a notification even for yourself", async () => {
    await assertFails(
      setDoc(doc(asUser(ALICE), `notifications/${ALICE}/items/n1`), { type: "like", read: false }),
    );
  });
});

describe("polls", () => {
  const votePath = `groups/${GROUP}/polls/${POLL}/votes/${BOB}`;
  it("allows a member to vote once and denies voting twice", async () => {
    const db = asUser(BOB);
    await assertSucceeds(setDoc(doc(db, votePath), { option: 0, createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db, votePath), { option: 1, createdAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(db, votePath)));
  });
  it("denies voting on behalf of someone else", async () => {
    await assertFails(
      setDoc(doc(asUser(ALICE), votePath), { option: 0, createdAt: serverTimestamp() }),
    );
  });
  it("denies a non-member voting", async () => {
    await assertFails(
      setDoc(doc(asUser(CAROL), `groups/${GROUP}/polls/${POLL}/votes/${CAROL}`), {
        option: 0,
        createdAt: serverTimestamp(),
      }),
    );
  });
  it("denies reading another member's vote", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), votePath), { option: 1 });
    });
    await assertFails(getDoc(doc(asUser(ALICE), votePath)));
  });
});

describe("confessions", () => {
  it("denies writing a confession directly", async () => {
    await assertFails(
      setDoc(doc(asUser(ALICE), "confessions/c2"), {
        text: "direct",
        hidden: false,
        createdAt: serverTimestamp(),
      }),
    );
  });
  it("denies updating or deleting a confession directly", async () => {
    await assertFails(updateDoc(doc(asUser(ALICE), "confessions/c1"), { hidden: true }));
    await assertFails(deleteDoc(doc(asUser(ALICE), "confessions/c1")));
  });
  it("denies writing anonymous comments directly", async () => {
    await assertFails(
      setDoc(doc(asUser(ALICE), "confessions/c1/comments/x"), { pseudonym: "Anonymous #1000", text: "hi" }),
    );
  });
  it("denies reading confession_owners, even for the owner", async () => {
    await assertFails(getDoc(doc(asUser(ALICE), "confession_owners/c1")));
    await assertFails(getDoc(doc(asUser(BOB), "confession_owners/c1")));
  });
});

describe("unverified accounts", () => {
  const unverified = {};
  it("may create their own user document unverified", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await deleteDoc(doc(ctx.firestore(), `users/${CAROL}`));
    });
    await assertSucceeds(
      setDoc(doc(asUser(CAROL, unverified), `users/${CAROL}`), {
        uid: CAROL,
        email: "carol@example.com",
        age: 20,
        emailVerified: false,
        createdAt: serverTimestamp(),
      }),
    );
  });
  it("may not create a user document claiming to be verified", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await deleteDoc(doc(ctx.firestore(), `users/${CAROL}`));
    });
    await assertFails(
      setDoc(doc(asUser(CAROL, unverified), `users/${CAROL}`), {
        uid: CAROL,
        email: "carol@example.com",
        age: 20,
        emailVerified: true,
        createdAt: serverTimestamp(),
      }),
    );
  });
  it("may not create a post", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), `users/${CAROL}`), { emailVerified: false });
    });
    await assertFails(
      setDoc(doc(asUser(CAROL, unverified), "posts/p9"), {
        authorId: CAROL,
        authorName: "Carol",
        text: "hello",
        mediaType: "none",
        likeCount: 0,
        commentCount: 0,
        reportCount: 0,
        hidden: false,
        createdAt: serverTimestamp(),
      }),
    );
  });
});

describe("friend requests and reports", () => {
  it("denies creating a friend request directly", async () => {
    await assertFails(
      setDoc(doc(asUser(CAROL), `friend_requests/${CAROL}_${ALICE}`), {
        from: CAROL,
        to: ALICE,
        status: "pending",
      }),
    );
  });
  it("denies reading the moderation queue without the admin claim", async () => {
    await assertFails(getDoc(doc(asUser(ALICE), "reports/post_x")));
  });
});
