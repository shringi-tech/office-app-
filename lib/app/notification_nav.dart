import 'package:flutter/widgets.dart';

import '../data/models/models.dart';
import 'router.dart';

/// Opens the item a notification refers to (DB-04, NT-04). Used by the
/// Notifications screen and by push-message taps. [context] may be null for
/// pushes handled through the root navigator.
Future<void> openNotificationTarget(BuildContext? context, String type, Map<String, String> data) async {
  final postId = data['postId'];
  final groupId = data['groupId'];
  final chatId = data['chatId'];
  final userId = data['userId'];
  final callId = data['callId'];
  switch (type) {
    case 'like':
    case 'comment':
      if (postId != null && postId.isNotEmpty) return AppNav.toPost(context, postId);
    case 'announcement':
      if (groupId != null) return AppNav.toGroup(context, groupId, tab: 0);
    case 'poll':
      if (groupId != null) return AppNav.toGroup(context, groupId, tab: 1);
    case 'join_request':
      if (groupId != null) return AppNav.toGroup(context, groupId, tab: 2);
    case 'group_invite':
      if (groupId != null) return AppNav.toGroup(context, groupId);
    case 'message':
    case 'missed_call':
      if (chatId != null && userId != null) return AppNav.toChat(context, chatId, userId);
    case 'call':
      if (callId != null) return AppNav.toIncomingCall(context, callId);
    case 'friend_request':
    case 'friend_accept':
      if (userId != null) return AppNav.toUser(context, userId);
  }
}

Future<void> openNotification(BuildContext? context, AppNotification n) => openNotificationTarget(context, n.type, n.data);
