import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/services/firebase_service.dart';

// ==========================================
// EVENTS
// ==========================================
abstract class SmartMailEvent extends Equatable {
  const SmartMailEvent();
  @override
  List<Object?> get props => [];
}

class SmartMailRefineRequested extends SmartMailEvent {
  final String rawText;
  final int variation;
  final String length;
  final String mode;

  const SmartMailRefineRequested({
    required this.rawText,
    this.variation = 1,
    this.length = 'Medium',
    this.mode = 'generate',
  });

  @override
  List<Object?> get props => [rawText, variation, length, mode];
}

class SmartMailSaveDraftRequested extends SmartMailEvent {
  final String originalText;
  final String refinedText;
  final String tone;
  final String? draftId;

  const SmartMailSaveDraftRequested({
    required this.originalText,
    required this.refinedText,
    required this.tone,
    this.draftId,
  });

  @override
  List<Object?> get props => [originalText, refinedText, tone, draftId];
}

class SmartMailFetchDraftsRequested extends SmartMailEvent {}

class SmartMailDeleteDraftRequested extends SmartMailEvent {
  final String draftId;
  const SmartMailDeleteDraftRequested(this.draftId);
  @override
  List<Object?> get props => [draftId];
}

// ==========================================
// STATES
// ==========================================
abstract class SmartMailState extends Equatable {
  const SmartMailState();
  @override
  List<Object?> get props => [];
}

class SmartMailInitial extends SmartMailState {}

class SmartMailLoading extends SmartMailState {}

class SmartMailRefined extends SmartMailState {
  final String originalText;
  final Map<String, String> refinedEmails;

  const SmartMailRefined({
    required this.originalText,
    required this.refinedEmails,
  });

  @override
  List<Object?> get props => [originalText, refinedEmails];
}

class SmartMailDraftsLoaded extends SmartMailState {
  final List<MailDraft> drafts;
  const SmartMailDraftsLoaded(this.drafts);
  @override
  List<Object?> get props => [drafts];
}

class SmartMailActionSuccess extends SmartMailState {
  final String actionType;
  const SmartMailActionSuccess(this.actionType);
  @override
  List<Object?> get props => [actionType];
}

class SmartMailError extends SmartMailState {
  final String message;
  const SmartMailError(this.message);
  @override
  List<Object?> get props => [message];
}

// ==========================================
// BLOC
// ==========================================
class SmartMailBloc extends Bloc<SmartMailEvent, SmartMailState> {
  final FirebaseService _service = FirebaseService.instance;

  SmartMailBloc() : super(SmartMailInitial()) {
    on<SmartMailRefineRequested>(_onRefineRequested);
    on<SmartMailSaveDraftRequested>(_onSaveDraftRequested);
    on<SmartMailFetchDraftsRequested>(_onFetchDraftsRequested);
    on<SmartMailDeleteDraftRequested>(_onDeleteDraftRequested);
  }

  Future<void> _onRefineRequested(SmartMailRefineRequested event, Emitter<SmartMailState> emit) async {
    emit(SmartMailLoading());
    try {
      final refinedMap = await _service.refineEmailMulti(
        event.rawText,
        variation: event.variation,
        length: event.length,
        mode: event.mode,
      );
      emit(SmartMailRefined(
        originalText: event.rawText,
        refinedEmails: refinedMap,
      ));
    } catch (e) {
      emit(SmartMailError(e.toString()));
    }
  }

  Future<void> _onSaveDraftRequested(SmartMailSaveDraftRequested event, Emitter<SmartMailState> emit) async {
    emit(SmartMailLoading());
    try {
      await _service.saveMailDraft(
        originalText: event.originalText,
        refinedText: event.refinedText,
        tone: event.tone,
        draftId: event.draftId,
      );
      emit(const SmartMailActionSuccess('save'));
      // Fetch latest drafts
      final drafts = await _service.fetchMailDrafts();
      emit(SmartMailDraftsLoaded(drafts));
    } catch (e) {
      emit(SmartMailError(e.toString()));
    }
  }

  Future<void> _onFetchDraftsRequested(SmartMailFetchDraftsRequested event, Emitter<SmartMailState> emit) async {
    emit(SmartMailLoading());
    try {
      final drafts = await _service.fetchMailDrafts();
      emit(SmartMailDraftsLoaded(drafts));
    } catch (e) {
      emit(SmartMailError(e.toString()));
    }
  }

  Future<void> _onDeleteDraftRequested(SmartMailDeleteDraftRequested event, Emitter<SmartMailState> emit) async {
    emit(SmartMailLoading());
    try {
      await _service.deleteMailDraft(event.draftId);
      emit(const SmartMailActionSuccess('delete'));
      // Fetch latest drafts
      final drafts = await _service.fetchMailDrafts();
      emit(SmartMailDraftsLoaded(drafts));
    } catch (e) {
      emit(SmartMailError(e.toString()));
    }
  }
}
