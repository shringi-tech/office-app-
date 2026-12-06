import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/services/firebase_service.dart';

// ==========================================
// EVENTS
// ==========================================
abstract class ConfessionEvent extends Equatable {
  const ConfessionEvent();
  @override
  List<Object?> get props => [];
}

class ConfessionLoadRequested extends ConfessionEvent {
  final bool isRefresh;
  const ConfessionLoadRequested({this.isRefresh = false});
  @override
  List<Object?> get props => [isRefresh];
}

class ConfessionLoadMoreRequested extends ConfessionEvent {}

class ConfessionCreateRequested extends ConfessionEvent {
  final String text;
  final bool savedToActivity;
  const ConfessionCreateRequested(this.text, {this.savedToActivity = false});
  @override
  List<Object?> get props => [text, savedToActivity];
}

class ConfessionReactRequested extends ConfessionEvent {
  final String confessionId;
  final String emoji;
  const ConfessionReactRequested({required this.confessionId, required this.emoji});
  @override
  List<Object?> get props => [confessionId, emoji];
}

class ConfessionReportRequested extends ConfessionEvent {
  final String confessionId;
  const ConfessionReportRequested(this.confessionId);
  @override
  List<Object?> get props => [confessionId];
}

class ConfessionBlockUserRequested extends ConfessionEvent {
  final String anonymousPosterId;
  const ConfessionBlockUserRequested(this.anonymousPosterId);
  @override
  List<Object?> get props => [anonymousPosterId];
}

// ==========================================
// STATES
// ==========================================
abstract class ConfessionState extends Equatable {
  const ConfessionState();
  @override
  List<Object?> get props => [];
}

class ConfessionInitial extends ConfessionState {}

class ConfessionLoading extends ConfessionState {}

class ConfessionLoaded extends ConfessionState {
  final List<Confession> confessions;
  final bool hasReachedMax;
  const ConfessionLoaded(this.confessions, {this.hasReachedMax = false});
  @override
  List<Object?> get props => [confessions, hasReachedMax];
}

class ConfessionActionInProgress extends ConfessionState {}

class ConfessionActionSuccess extends ConfessionState {
  final String actionType;
  const ConfessionActionSuccess(this.actionType);
  @override
  List<Object?> get props => [actionType];
}

class ConfessionError extends ConfessionState {
  final String message;
  const ConfessionError(this.message);
  @override
  List<Object?> get props => [message];
}

// ==========================================
// BLOC
// ==========================================
class ConfessionBloc extends Bloc<ConfessionEvent, ConfessionState> {
  final FirebaseService _service = FirebaseService.instance;
  List<Confession> _currentConfessions = [];
  bool _hasReachedMax = false;

  ConfessionBloc() : super(ConfessionInitial()) {
    on<ConfessionLoadRequested>(_onLoadRequested);
    on<ConfessionLoadMoreRequested>(_onLoadMoreRequested);
    on<ConfessionCreateRequested>(_onCreateRequested);
    on<ConfessionReactRequested>(_onReactRequested);
    on<ConfessionReportRequested>(_onReportRequested);
    on<ConfessionBlockUserRequested>(_onBlockUserRequested);
  }

  Future<void> _onLoadRequested(ConfessionLoadRequested event, Emitter<ConfessionState> emit) async {
    if (event.isRefresh) {
      _hasReachedMax = false;
      _currentConfessions.clear();
    }

    if (_currentConfessions.isEmpty) {
      emit(ConfessionLoading());
    }

    try {
      final list = await _service.fetchConfessions(limit: 10);
      _currentConfessions = list;
      _hasReachedMax = list.length < 10;
      emit(ConfessionLoaded(List.from(_currentConfessions), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(ConfessionError(e.toString()));
    }
  }

  Future<void> _onLoadMoreRequested(ConfessionLoadMoreRequested event, Emitter<ConfessionState> emit) async {
    if (_hasReachedMax || state is ConfessionLoading) return;

    try {
      final lastId = _currentConfessions.isNotEmpty ? _currentConfessions.last.id : null;
      final list = await _service.fetchConfessions(limit: 10, lastConfessionId: lastId);
      if (list.isEmpty) {
        _hasReachedMax = true;
      } else {
        _currentConfessions.addAll(list);
        _hasReachedMax = list.length < 10;
      }
      emit(ConfessionLoaded(List.from(_currentConfessions), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(ConfessionError(e.toString()));
    }
  }

  Future<void> _onCreateRequested(ConfessionCreateRequested event, Emitter<ConfessionState> emit) async {
    emit(ConfessionActionInProgress());
    try {
      final newConf = await _service.createConfession(event.text, savedToActivity: event.savedToActivity);
      _currentConfessions.insert(0, newConf);
      emit(const ConfessionActionSuccess('create'));
      emit(ConfessionLoaded(List.from(_currentConfessions), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(ConfessionError(e.toString().replaceAll("Exception: ", "")));
    }
  }

  Future<void> _onReactRequested(ConfessionReactRequested event, Emitter<ConfessionState> emit) async {
    try {
      final updated = await _service.reactToConfession(event.confessionId, event.emoji);
      final idx = _currentConfessions.indexWhere((c) => c.id == event.confessionId);
      if (idx != -1) {
        _currentConfessions[idx] = updated;
      }
      emit(ConfessionLoaded(List.from(_currentConfessions), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(ConfessionError(e.toString()));
    }
  }

  Future<void> _onReportRequested(ConfessionReportRequested event, Emitter<ConfessionState> emit) async {
    try {
      await _service.reportConfession(event.confessionId);
      // Remove local copy since it might have been auto-deleted if reports count >= 5
      _currentConfessions.removeWhere((c) => c.id == event.confessionId);
      emit(const ConfessionActionSuccess('report'));
      emit(ConfessionLoaded(List.from(_currentConfessions), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(ConfessionError(e.toString()));
    }
  }

  Future<void> _onBlockUserRequested(ConfessionBlockUserRequested event, Emitter<ConfessionState> emit) async {
    emit(ConfessionActionInProgress());
    try {
      await _service.blockAnonymousUser(event.anonymousPosterId);
      _currentConfessions.removeWhere((c) => c.anonymousPosterId == event.anonymousPosterId);
      emit(const ConfessionActionSuccess('block'));
      emit(ConfessionLoaded(List.from(_currentConfessions), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(ConfessionError(e.toString()));
    }
  }
}
