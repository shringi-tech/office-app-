import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

class ChatsState extends Equatable {
  /// Profiles of chat partners and request senders, by uid.
  final Map<String, PublicProfile> profiles;
  final bool loading;
  final String? error;

  /// Friend requests with an Accept or Decline in progress.
  final Set<String> busyRequests;

  const ChatsState({
    this.profiles = const {},
    this.loading = false,
    this.error,
    this.busyRequests = const {},
  });

  ChatsState copyWith({
    Map<String, PublicProfile>? profiles,
    bool? loading,
    String? error,
    bool clearError = false,
    Set<String>? busyRequests,
  }) =>
      ChatsState(
        profiles: profiles ?? this.profiles,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
        busyRequests: busyRequests ?? this.busyRequests,
      );

  @override
  List<Object?> get props => [profiles, loading, error, busyRequests];
}

/// Profile cache for the Chats tab and the friend request actions. The chat
/// and request lists themselves come from [BadgesCubit], so this cubit opens
/// no streams of its own.
class ChatsCubit extends Cubit<ChatsState> {
  final ProfileRepository profiles;
  final SocialRepository social;
  final Set<String> _inFlight = {};

  ChatsCubit({required this.profiles, required this.social}) : super(const ChatsState());

  /// The uids whose profiles the tab needs: the other participant of every
  /// chat (resolved from the participants array, MS-04) and every requester.
  static List<String> neededUids(String me, List<Chat> chats, List<FriendRequest> requests) {
    final out = <String>{};
    for (final c in chats) {
      final other = c.otherOf(me);
      if (other.isNotEmpty) out.add(other);
    }
    for (final r in requests) {
      if (r.from.isNotEmpty) out.add(r.from);
    }
    return out.toList();
  }

  /// Loads the profiles not yet cached. With [force], reloads all of them
  /// (used by pull to refresh so presence stays current).
  Future<void> ensure(List<String> uids, {bool force = false}) async {
    final missing = uids.where((u) => (force || !state.profiles.containsKey(u)) && !_inFlight.contains(u)).toList();
    if (missing.isEmpty) return;
    _inFlight.addAll(missing);
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final list = await profiles.getProfiles(missing);
      if (isClosed) return;
      final next = Map<String, PublicProfile>.of(state.profiles);
      for (final p in list) {
        next[p.uid] = p;
      }
      emit(state.copyWith(profiles: Map.unmodifiable(next), loading: false));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: errorText(e)));
    } finally {
      _inFlight.removeAll(missing);
    }
  }

  /// Accepts or declines a friend request. Throws on failure so the screen
  /// can show the reason.
  Future<void> respond(String requestId, bool accept) async {
    if (state.busyRequests.contains(requestId)) return;
    emit(state.copyWith(busyRequests: Set.unmodifiable({...state.busyRequests, requestId})));
    try {
      await social.respond(requestId, accept);
    } finally {
      if (!isClosed) {
        emit(state.copyWith(busyRequests: Set.unmodifiable({...state.busyRequests}..remove(requestId))));
      }
    }
  }
}
