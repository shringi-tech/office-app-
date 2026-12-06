import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/models.dart';
import '../repos.dart';

class BadgesState extends Equatable {
  final int notifications;
  final int chats;
  final int requests;
  final List<Chat> chatList;
  final List<AppNotification> notificationList;
  final List<FriendRequest> requestList;

  /// True once the chats stream has delivered its first list.
  final bool chatsLoaded;
  const BadgesState({
    this.chatsLoaded = false,
    this.notifications = 0,
    this.chats = 0,
    this.requests = 0,
    this.chatList = const [],
    this.notificationList = const [],
    this.requestList = const [],
  });
  @override
  List<Object?> get props => [notifications, chats, requests, chatList, notificationList, requestList, chatsLoaded];
}

/// One shared set of streams for badge counts and lists, created once per
/// signed-in session rather than inside build methods (DB-03, P3).
/// Screens may read the lists from here to avoid opening extra listeners.
class BadgesCubit extends Cubit<BadgesState> {
  final Repos repos;
  final String uid;
  final List<StreamSubscription> _subs = [];

  /// A cubit that never subscribes, for screens shown before sign-in.
  BadgesCubit.empty(this.repos)
      : uid = '',
        super(const BadgesState());

  BadgesCubit(this.repos, this.uid) : super(const BadgesState()) {
    _subs.add(repos.notifications.watch(uid).listen((list) {
      emit(_copy(notifications: list.where((n) => !n.read).length, notificationList: list));
    }, onError: (_) {}));
    _subs.add(repos.chat.chats(uid).listen((list) {
      emit(_copy(chats: list.fold<int>(0, (s, c) => s + c.unreadFor(uid)), chatList: list, chatsLoaded: true));
    }, onError: (_) {}));
    _subs.add(repos.social.incomingRequests(uid).listen((list) {
      emit(_copy(requests: list.length, requestList: list));
    }, onError: (_) {}));
  }

  BadgesState _copy({
    int? notifications,
    int? chats,
    int? requests,
    List<Chat>? chatList,
    List<AppNotification>? notificationList,
    List<FriendRequest>? requestList,
    bool? chatsLoaded,
  }) =>
      BadgesState(
        chatsLoaded: chatsLoaded ?? state.chatsLoaded,
        notifications: notifications ?? state.notifications,
        chats: chats ?? state.chats,
        requests: requests ?? state.requests,
        chatList: chatList ?? state.chatList,
        notificationList: notificationList ?? state.notificationList,
        requestList: requestList ?? state.requestList,
      );

  @override
  Future<void> close() {
    for (final s in _subs) {
      s.cancel();
    }
    return super.close();
  }
}
