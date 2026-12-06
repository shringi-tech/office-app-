import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/config/app_config.dart';
import '../../../data/models/models.dart';

class SearchPeopleState extends Equatable {
  final String query;
  final bool loading;
  final String? error;
  final List<PublicProfile> results;
  final Map<String, Relation> relations;
  final Set<String> busy;

  const SearchPeopleState({
    this.query = '',
    this.loading = false,
    this.error,
    this.results = const [],
    this.relations = const {},
    this.busy = const {},
  });

  SearchPeopleState copyWith({
    String? query,
    bool? loading,
    String? error,
    bool clearError = false,
    List<PublicProfile>? results,
    Map<String, Relation>? relations,
    Set<String>? busy,
  }) =>
      SearchPeopleState(
        query: query ?? this.query,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
        results: results ?? this.results,
        relations: relations ?? this.relations,
        busy: busy ?? this.busy,
      );

  @override
  List<Object?> get props => [query, loading, error, results, relations, busy];
}

/// People search with debounce and stale-response protection (PF-06).
class SearchPeopleCubit extends Cubit<SearchPeopleState> {
  final Repos repos;
  final String me;
  Timer? _debounce;
  int _req = 0;

  SearchPeopleCubit(this.repos, this.me) : super(const SearchPeopleState());

  void onQueryChanged(String raw) {
    final q = raw.trim();
    _debounce?.cancel();
    if (q.isEmpty) {
      _req++;
      emit(const SearchPeopleState());
      return;
    }
    emit(state.copyWith(query: q, loading: true, clearError: true));
    _debounce = Timer(AppConfig.searchDebounce, () => _run(q));
  }

  void retry() {
    if (state.query.isNotEmpty) _run(state.query);
  }

  Future<void> _run(String q) async {
    final id = ++_req;
    if (!isClosed) emit(state.copyWith(query: q, loading: true, clearError: true));
    try {
      final found = await repos.profiles.search(q);
      if (isClosed || id != _req) return;
      final list = found.take(AppConfig.searchLimit).toList();
      final rels = await _relationsFor(list);
      if (isClosed || id != _req) return;
      emit(state.copyWith(loading: false, results: List.unmodifiable(list), relations: Map.unmodifiable(rels)));
    } catch (e) {
      if (isClosed || id != _req) return;
      emit(state.copyWith(loading: false, error: errorText(e)));
    }
  }

  Future<Map<String, Relation>> _relationsFor(List<PublicProfile> list) async {
    final pairs = await Future.wait(list.map((p) async {
      if (p.uid == me) return MapEntry(p.uid, Relation.self);
      try {
        return MapEntry(p.uid, await repos.social.relationTo(me, p.uid));
      } catch (_) {
        return MapEntry(p.uid, Relation.none);
      }
    }));
    return Map.fromEntries(pairs);
  }

  /// Re-reads relations after returning from a profile.
  Future<void> refreshRelations() async {
    if (state.results.isEmpty) return;
    final id = _req;
    final rels = await _relationsFor(state.results);
    if (isClosed || id != _req) return;
    emit(state.copyWith(relations: Map.unmodifiable(rels)));
  }

  /// Sends a friend request. Returns an error message, or null.
  Future<String?> add(String uid) async {
    if (state.busy.contains(uid)) return null;
    emit(state.copyWith(busy: {...state.busy, uid}));
    try {
      await repos.social.sendRequest(uid);
      if (!isClosed) {
        emit(state.copyWith(
          busy: {...state.busy}..remove(uid),
          relations: Map.unmodifiable({...state.relations, uid: Relation.requestSent}),
        ));
      }
      return null;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(busy: {...state.busy}..remove(uid)));
      return errorText(e);
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
