import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

class NotificationsActionState extends Equatable {
  /// Items marked read locally before the shared stream catches up.
  final Set<String> readIds;

  /// Items deleted locally before the shared stream catches up.
  final Set<String> removedIds;
  final bool markingAll;

  const NotificationsActionState({this.readIds = const {}, this.removedIds = const {}, this.markingAll = false});

  NotificationsActionState copyWith({Set<String>? readIds, Set<String>? removedIds, bool? markingAll}) => NotificationsActionState(
    readIds: readIds ?? this.readIds,
    removedIds: removedIds ?? this.removedIds,
    markingAll: markingAll ?? this.markingAll,
  );

  /// Applies local changes to the shared list from BadgesCubit.
  List<AppNotification> apply(List<AppNotification> source) =>
      List.unmodifiable(source.where((n) => !removedIds.contains(n.id)).map((n) => !n.read && readIds.contains(n.id) ? n.markRead() : n));

  @override
  List<Object?> get props => [readIds, removedIds, markingAll];
}

/// Actions on the notification list (NT-04). The list itself comes from the
/// shared BadgesCubit stream, so no extra listener is opened here.
class NotificationsCubit extends Cubit<NotificationsActionState> {
  final NotificationRepository repo;
  final String uid;
  NotificationsCubit(this.repo, this.uid) : super(const NotificationsActionState());

  Future<void> markRead(AppNotification n) async {
    if (n.read || state.readIds.contains(n.id)) return;
    emit(state.copyWith(readIds: {...state.readIds, n.id}));
    try {
      await repo.markRead(uid, n.id);
    } catch (_) {
      if (!isClosed) emit(state.copyWith(readIds: {...state.readIds}..remove(n.id)));
      rethrow;
    }
  }

  Future<void> markAllRead(List<AppNotification> current) async {
    if (state.markingAll) return;
    final before = state.readIds;
    emit(state.copyWith(markingAll: true, readIds: {...before, ...current.where((n) => !n.read).map((n) => n.id)}));
    try {
      await repo.markAllRead(uid);
      if (!isClosed) emit(state.copyWith(markingAll: false));
    } catch (_) {
      if (!isClosed) emit(state.copyWith(markingAll: false, readIds: before));
      rethrow;
    }
  }

  Future<void> delete(AppNotification n) async {
    emit(state.copyWith(removedIds: {...state.removedIds, n.id}));
    try {
      await repo.delete(uid, n.id);
    } catch (_) {
      if (!isClosed) emit(state.copyWith(removedIds: {...state.removedIds}..remove(n.id)));
      rethrow;
    }
  }
}
