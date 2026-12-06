import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../core/config/app_config.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

const _keep = Object();

class InviteState extends Equatable {
  final String query;
  final List<PublicProfile>? results;
  final bool loading;
  final String? error;
  final Set<String> invited;
  final Set<String> busy;

  const InviteState({
    this.query = '',
    this.results,
    this.loading = false,
    this.error,
    this.invited = const {},
    this.busy = const {},
  });

  InviteState copyWith({
    String? query,
    Object? results = _keep,
    bool? loading,
    Object? error = _keep,
    Set<String>? invited,
    Set<String>? busy,
  }) =>
      InviteState(
        query: query ?? this.query,
        results: identical(results, _keep) ? this.results : results as List<PublicProfile>?,
        loading: loading ?? this.loading,
        error: identical(error, _keep) ? this.error : error as String?,
        invited: invited ?? this.invited,
        busy: busy ?? this.busy,
      );

  @override
  List<Object?> get props => [query, results, loading, error, invited, busy];
}

/// Searches people and sends consent-based group invitations (GR-04).
class InviteCubit extends Cubit<InviteState> {
  final ProfileRepository profiles;
  final GroupRepository groups;
  final String groupId;

  /// The caller and existing members, left out of the results.
  final Set<String> exclude;
  Timer? _debounce;
  int _searchId = 0;

  InviteCubit({required this.profiles, required this.groups, required this.groupId, required this.exclude})
      : super(const InviteState());

  void setQuery(String q) {
    emit(state.copyWith(query: q));
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      _searchId++;
      emit(state.copyWith(results: null, loading: false, error: null));
      return;
    }
    _debounce = Timer(AppConfig.searchDebounce, search);
  }

  Future<void> search() async {
    final q = state.query.trim();
    if (q.isEmpty) return;
    final id = ++_searchId;
    emit(state.copyWith(loading: true, error: null));
    try {
      final found = await profiles.search(q);
      if (isClosed || id != _searchId) return;
      emit(state.copyWith(
        loading: false,
        results: List<PublicProfile>.unmodifiable(found.where((p) => !exclude.contains(p.uid))),
      ));
    } catch (e) {
      if (isClosed || id != _searchId) return;
      emit(state.copyWith(loading: false, error: errorText(e)));
    }
  }

  Future<void> invite(String uid) async {
    if (state.busy.contains(uid) || state.invited.contains(uid)) return;
    emit(state.copyWith(busy: Set<String>.unmodifiable({...state.busy, uid})));
    try {
      await groups.invite(groupId, uid);
      if (!isClosed) emit(state.copyWith(invited: Set<String>.unmodifiable({...state.invited, uid})));
    } finally {
      if (!isClosed) emit(state.copyWith(busy: Set<String>.unmodifiable({...state.busy}..remove(uid))));
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
