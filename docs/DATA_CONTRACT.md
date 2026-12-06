**CONFIDENTIAL**

# Office Lafada data contract

This file is the single source of truth shared by the Flutter client (`lib/`) and the backend (`functions/`, `firestore.rules`, `storage.rules`). It implements sections 9 and 10 of the PRD. Field names are exact. All timestamps are Firestore server timestamps.

## 1. Collections

| Path | Fields | Client may | Server (Functions) |
|---|---|---|---|
| `users/{uid}` (private) | uid, email, age, friends (string[]), blockedUsers (string[]), blockedPosterKeys (string[]), hasSeenWalkthrough (bool), emailVerified (bool), settings {pushEnabled bool, pushCategories {likes, groups, messages, friends, calls: bool}, privateProfile bool, themeMode "light"/"dark"/"system", language string}, fcmTokens (string[]), createdAt | Owner reads. Owner creates once with emailVerified false. Owner updates only: age, hasSeenWalkthrough, settings, fcmTokens, blockedUsers | Writes friends, blockedPosterKeys, emailVerified |
| `public_profiles/{uid}` | uid, name, nameLower, username (always starts with "@"), usernameLower (without "@"), bio, role "student"/"employee", organization, profilePicUrl, privateProfile (bool), friendCount, postCount, lastSeen | Any signed-in user reads. Owner creates and updates all fields except friendCount, postCount | Maintains friendCount, postCount |
| `usernames/{usernameLower}` | uid | Signed-in read. Owner creates (claims) and deletes own | |
| `posts/{postId}` | authorId, authorName, authorAvatar, authorRole, authorOrg, text, mediaType "none"/"image"/"video", mediaUrl, mediaPath, likeCount, commentCount, reportCount, hidden (bool), createdAt | Signed-in reads where hidden == false. Author creates (counts 0, hidden false) and deletes | Counters, hidden |
| `posts/{postId}/likes/{uid}` | uid, postId, createdAt (collection-group index uid ASC, createdAt DESC) | Owner (uid) creates and deletes | onCreate and onDelete adjust likeCount; onCreate notifies author |
| `posts/{postId}/comments/{commentId}` | postId, authorId, authorName, authorAvatar, text, createdAt (collection-group index authorId ASC, createdAt DESC) | Signed-in read; author creates and deletes | commentCount |
| `posts/{postId}/reports/{uid}` | reason, createdAt | Owner creates once | reportCount; at 5 sets hidden true and writes `reports/{id}` |
| `groups/{groupId}` | name, nameLower, type "College"/"School"/"Office/Company", ownerId, isOpen (bool), membersCanPost (bool), memberCount, createdAt | Signed-in read | All writes via callables |
| `groups/{groupId}/members/{uid}` | uid, role "owner"/"admin"/"member", name, avatar, joinedAt | Members read | Callables |
| `groups/{groupId}/joinRequests/{uid}` | uid, name, avatar, createdAt | Owner/admin read; requester reads own | Callables |
| `groups/{groupId}/announcements/{id}` | authorId, authorName, title, content, mediaType, mediaUrl, createdAt | Members read; owner/admin (or any member if membersCanPost) create | Notifies members |
| `groups/{groupId}/polls/{pollId}` | question, category "mood"/"hr_scenario"/"employee_vs_management"/"truth_bomb"/"weekly_challenge", options (string[], 2 to 5), voteCounts (map "0".."4" to int), totalVotes, imageUrl, creatorId, anonymous (bool, true for hr_scenario), createdAt | Members read; members create with zero counts | Counters; notifies members |
| `groups/{groupId}/polls/{pollId}/votes/{uid}` | option (int), createdAt | Member creates own once, never updates or deletes. Readable only by own uid | Increments voteCounts and totalVotes |
| `users/{uid}/memberships/{groupId}` | groupId, name, type, role, joinedAt | Owner reads | Callables maintain |
| `users/{uid}/groupInvites/{groupId}` | groupId, groupName, invitedBy, invitedByName, createdAt | Owner reads | Callables |
| `confessions/{id}` | text, avatarSeed, posterKey, reactions {laugh, sad, skull, handshake, fire: int}, commentCount, reportCount, hidden (bool), createdAt | Signed-in reads where hidden == false. No client writes | createConfession, deleteConfession, counters |
| `confession_owners/{id}` | uid, savedToActivity | None | Functions only |
| `confessions/{id}/reactions/{uid}` | type "laugh"/"sad"/"skull"/"handshake"/"fire" | Owner creates, updates, deletes; owner reads own | Recomputes reactions counters |
| `confessions/{id}/comments/{cid}` | pseudonym ("Anonymous #1234"), avatarSeed, text, createdAt | Signed-in read | addConfessionComment only |
| `confessions/{id}/reports/{uid}` | reason, createdAt | Owner creates once | At 5 hides and queues `reports` |
| `users/{uid}/savedConfessions/{id}` | text, createdAt | Owner reads and deletes | createConfession writes when savedToActivity |
| `chats/{chatId}` (chatId = sorted uids joined by "_") | participants (string[2]), lastMessage, lastMessageAt, lastSenderId, unread {uid: int}, createdAt | Participants read; participant may set only their own `unread.{uid}` to 0 | Created by respondFriendRequest; message trigger updates last* and unread |
| `chats/{chatId}/messages/{id}` | senderId, type "text"/"emoji"/"image"/"system"/"call", text, imageUrl, seen (bool), createdAt | Participants read; sender creates (seen false, senderId == uid); recipient may update only `seen` to true | onCreate: chat summary, unread, notification |
| `friend_requests/{fromUid_toUid}` | from, to, fromName, fromAvatar, status "pending"/"accepted"/"declined", createdAt, respondedAt | Sender and receiver read | sendFriendRequest, respondFriendRequest, removeFriend |
| `notifications/{uid}/items/{id}` | type "like"/"comment"/"group_invite"/"join_request"/"announcement"/"poll"/"message"/"friend_request"/"friend_accept"/"call"/"missed_call", title, body, data {postId?, groupId?, chatId?, requestId?, callId?, userId?}, read (bool), createdAt | Owner reads, updates `read` only, deletes | Created only by functions; onCreate sends FCM if allowed by settings |
| `users/{uid}/drafts/{id}` | originalText, refinedText, tone, category, updatedAt | Owner full access | |
| `calls/{callId}` | callerId, callerName, callerAvatar, calleeId, chatId, channel, isVideo, status "ringing"/"accepted"/"declined"/"ended"/"missed", createdAt, updatedAt | Caller creates (status ringing); caller and callee read and update status | onCreate notifies callee; marks missed after 45 s |
| `reports/{id}` | targetType "post"/"confession", targetId, count, status "open"/"resolved", createdAt | Admin (custom claim `admin == true`) read and update | Functions create |
| `email_codes/{uid}` | hash, expiresAt, attempts, sentCount, windowStart | None | Functions only |
| `rate_limits/{key}` | count, windowStart | None | Functions only |
| `admin_log/{id}` | actor, action, target, createdAt | Admin read | Functions write |

## 2. Callable functions (region us-central1, App Check enforced, auth required)

| Name | Input | Output |
|---|---|---|
| `generateEmails` | rawText, mode "generate"/"correct", length "Short"/"Medium"/"Long", variation int, greeting "formal"/"firstName", recipientName? | { category, emails: [{tone, text}] (exactly five), source "ai" } |
| `requestEmailVerification` | none | { sent: true, expiresInMinutes: 10 } |
| `verifyEmailCode` | code (6 digits) | { verified: true } |
| `createConfession` | text, savedToActivity | { id } |
| `deleteConfession` | id | { deleted: true } |
| `addConfessionComment` | id, text | { id, pseudonym } |
| `blockConfessionPoster` | id | { blocked: true } |
| `getMyPosterKey` | none | { posterKey } |
| `createGroup` | name, type, isOpen | { groupId } |
| `requestJoin` | groupId | { status "joined"/"requested" } |
| `respondJoin` | groupId, uid, approve | { ok } |
| `inviteToGroup` | groupId, uid | { ok } |
| `respondInvite` | groupId, accept | { ok } |
| `leaveGroup` | groupId | { ok } |
| `setMemberRole` | groupId, uid, role "admin"/"member" | { ok } |
| `removeMember` | groupId, uid | { ok } |
| `deleteGroup` | groupId | { ok } |
| `transferOwnership` | groupId, uid (owner only; caller becomes admin) | { ok } |
| `updateGroupSettings` | groupId, isOpen?, membersCanPost? | { ok } |
| `sendFriendRequest` | toUid | { requestId } |
| `respondFriendRequest` | requestId, accept | { chatId? } |
| `removeFriend` | uid | { ok } |
| `blockUser` | uid | { ok } |
| `issueCallToken` | callId | { appId, token, channel, uid } |
| `deleteAccountData` | none | { ok } |

## 3. Storage paths

`users/{uid}/avatar/{file}`, `posts/{uid}/{postId}/{file}`, `chats/{chatId}/{uid}/{file}`, `groups/{groupId}/{uid}/{file}`. Images up to 10 MB (`image/*`), videos up to 100 MB (`video/*`). Writes only by the owning uid (and chat participant or group member for those paths); reads by signed-in users.

## 4. Composite indexes

`posts`: hidden ASC, createdAt DESC. `confessions`: hidden ASC, createdAt DESC. `notifications/items` (collection group not needed): createdAt DESC is single-field. `chats`: participants ARRAY_CONTAINS, lastMessageAt DESC. `public_profiles`: usernameLower ASC (prefix), nameLower ASC (prefix) are single-field. `friend_requests`: to ASC, status ASC, createdAt DESC. `groups`: nameLower ASC. `posts` by author: authorId ASC, hidden ASC, createdAt DESC.

## 5. Notification catalogue (PRD Appendix A)

| Type | Title |
|---|---|
| like | Someone liked your post |
| group_invite | New group invitation |
| announcement | Your boss has spoken |
| poll | Your team wants your opinion |
| message | {name} slid into your messages |
| friend_request | Someone wants to connect |
| missed_call | Missed call from {name} |
| join_request | New request to join {group} |

**CONFIDENTIAL**
