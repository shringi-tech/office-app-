/**
 * Office Lafada Cloud Functions (second generation, Node.js 22).
 * Each feature lives in its own module; this file only re-exports.
 */
export { requestEmailVerification, verifyEmailCode } from "./email";
export { generateEmails } from "./mail";
export {
  addConfessionComment,
  blockConfessionPoster,
  createConfession,
  deleteConfession,
  getMyPosterKey,
  onConfessionReactionWritten,
} from "./confessions";
export {
  createGroup,
  deleteGroup,
  inviteToGroup,
  leaveGroup,
  onAnnouncementCreated,
  onPollCreated,
  onPollVote,
  removeMember,
  requestJoin,
  respondInvite,
  respondJoin,
  setMemberRole,
  transferOwnership,
  updateGroupSettings,
} from "./groups";
export { blockUser, removeFriend, respondFriendRequest, sendFriendRequest } from "./friends";
export { onMessageCreated } from "./chat";
export { onNotificationCreated } from "./notifications";
export { issueCallToken, markMissedCalls, onCallCreated } from "./calls";
export { deleteAccountData } from "./account";
export {
  dailyCleanup,
  onCommentCreated,
  onCommentDeleted,
  onLikeCreated,
  onLikeDeleted,
  onPostCreated,
  onPostDeleted,
} from "./counters";
export { moderateConfession, onConfessionReported, onPostReported } from "./moderation";
