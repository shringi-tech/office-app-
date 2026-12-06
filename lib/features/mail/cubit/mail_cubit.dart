import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

/// Generation modes sent to the server (DATA_CONTRACT generateEmails).
class MailMode {
  MailMode._();
  static const generate = 'generate';
  static const correct = 'correct';
}

/// Greeting styles sent to the server (SM-11).
class MailGreeting {
  MailGreeting._();
  static const formal = 'formal';
  static const firstName = 'firstName';
}

const mailLengths = ['Short', 'Medium', 'Long'];

class MailState extends Equatable {
  final String mode;
  final String length;
  final String greeting;

  /// True while the first set of five emails is being generated.
  final bool generating;

  /// True while "Generate more tones" is running.
  final bool loadingMore;

  /// Current results. Empty when the form is shown.
  final List<GeneratedEmail> emails;
  final String category;
  final bool fromFallback;
  final int variation;

  /// Inputs used for the current results, reused for more tones and drafts.
  final String rawText;
  final String recipientName;

  /// Draft id per result index, so saving again updates the same draft.
  final Map<int, String> savedIds;

  /// Result indexes currently being saved.
  final Set<int> saving;

  /// Set when a saved draft was loaded for editing; result 0 is that draft.
  final String? editingDraftId;

  const MailState({
    this.mode = MailMode.generate,
    this.length = 'Medium',
    this.greeting = MailGreeting.formal,
    this.generating = false,
    this.loadingMore = false,
    this.emails = const [],
    this.category = 'general',
    this.fromFallback = false,
    this.variation = 1,
    this.rawText = '',
    this.recipientName = '',
    this.savedIds = const {},
    this.saving = const {},
    this.editingDraftId,
  });

  bool get hasResults => emails.isNotEmpty;
  bool get busy => generating || loadingMore;

  MailState copyWith({
    String? mode,
    String? length,
    String? greeting,
    bool? generating,
    bool? loadingMore,
    List<GeneratedEmail>? emails,
    String? category,
    bool? fromFallback,
    int? variation,
    String? rawText,
    String? recipientName,
    Map<int, String>? savedIds,
    Set<int>? saving,
    String? Function()? editingDraftId,
  }) =>
      MailState(
        mode: mode ?? this.mode,
        length: length ?? this.length,
        greeting: greeting ?? this.greeting,
        generating: generating ?? this.generating,
        loadingMore: loadingMore ?? this.loadingMore,
        emails: emails ?? this.emails,
        category: category ?? this.category,
        fromFallback: fromFallback ?? this.fromFallback,
        variation: variation ?? this.variation,
        rawText: rawText ?? this.rawText,
        recipientName: recipientName ?? this.recipientName,
        savedIds: savedIds ?? this.savedIds,
        saving: saving ?? this.saving,
        editingDraftId: editingDraftId == null ? this.editingDraftId : editingDraftId(),
      );

  @override
  List<Object?> get props => [
        mode,
        length,
        greeting,
        generating,
        loadingMore,
        emails,
        category,
        fromFallback,
        variation,
        rawText,
        recipientName,
        savedIds,
        saving,
        editingDraftId,
      ];
}

/// Smart Mail write flow (SM-01, SM-03, SM-07, SM-10, SM-11).
class MailCubit extends Cubit<MailState> {
  final MailRepository repo;
  final String uid;
  MailCubit(this.repo, this.uid) : super(const MailState());

  void setMode(String m) => emit(state.copyWith(mode: m));
  void setLength(String l) => emit(state.copyWith(length: l));
  void setGreeting(String g) => emit(state.copyWith(greeting: g));

  /// Generates five emails. Throws [AppException] or other errors to the
  /// caller, which shows them in a snackbar.
  Future<void> generate({required String rawText, required String recipientName, required String senderName}) async {
    if (state.busy) return;
    emit(state.copyWith(generating: true));
    try {
      final res = await repo.generate(
        rawText: rawText,
        mode: state.mode,
        length: state.length,
        variation: 1,
        greeting: state.greeting,
        senderName: senderName,
        recipientName: recipientName,
      );
      emit(state.copyWith(
        generating: false,
        emails: _personalise(res.emails, recipientName),
        category: res.category,
        fromFallback: res.fromFallback,
        variation: 1,
        rawText: rawText,
        recipientName: recipientName,
        savedIds: const {},
        saving: const {},
        editingDraftId: () => null,
      ));
    } catch (_) {
      emit(state.copyWith(generating: false));
      rethrow;
    }
  }

  /// Increments the variation and appends five more emails (SM-07).
  Future<void> generateMore({required String senderName}) async {
    if (state.busy || state.rawText.trim().isEmpty) return;
    final next = state.variation + 1;
    emit(state.copyWith(loadingMore: true));
    try {
      final res = await repo.generate(
        rawText: state.rawText,
        mode: state.mode,
        length: state.length,
        variation: next,
        greeting: state.greeting,
        senderName: senderName,
        recipientName: state.recipientName,
      );
      emit(state.copyWith(
        loadingMore: false,
        emails: List.unmodifiable([...state.emails, ..._personalise(res.emails, state.recipientName)]),
        variation: next,
        fromFallback: state.fromFallback || res.fromFallback,
      ));
    } catch (_) {
      emit(state.copyWith(loadingMore: false));
      rethrow;
    }
  }

  /// Shows a saved draft as the current result; saving it again updates the
  /// same draft id (SM-08).
  void loadDraft(MailDraft d) {
    emit(state.copyWith(
      emails: List.unmodifiable([GeneratedEmail(d.tone, d.refinedText)]),
      category: d.category,
      fromFallback: false,
      variation: 1,
      rawText: d.originalText,
      recipientName: '',
      savedIds: {0: d.id},
      saving: const {},
      editingDraftId: () => d.id,
    ));
  }

  /// Returns to the form, keeping the chosen settings.
  void clearResults() => emit(state.copyWith(
        emails: const [],
        savedIds: const {},
        saving: const {},
        fromFallback: false,
        editingDraftId: () => null,
      ));

  /// Saves result [index] with [text]. Returns true when it updated an
  /// existing draft.
  Future<bool> saveDraft(int index, String text) async {
    if (index < 0 || index >= state.emails.length || state.saving.contains(index)) return false;
    final existing = state.savedIds[index];
    final id = existing ?? _newDraftId();
    emit(state.copyWith(saving: {...state.saving, index}));
    try {
      await repo.saveDraft(
        uid,
        MailDraft(
          id: id,
          originalText: state.rawText,
          refinedText: text,
          tone: state.emails[index].tone,
          category: state.category,
        ),
      );
      final emails = List<GeneratedEmail>.of(state.emails);
      emails[index] = GeneratedEmail(emails[index].tone, text);
      emit(state.copyWith(
        emails: List.unmodifiable(emails),
        savedIds: {...state.savedIds, index: id},
        saving: {...state.saving}..remove(index),
      ));
      return existing != null;
    } catch (_) {
      emit(state.copyWith(saving: {...state.saving}..remove(index)));
      rethrow;
    }
  }

  static String _newDraftId() {
    final t = DateTime.now().microsecondsSinceEpoch;
    return 'd$t';
  }

  /// Uses the recipient's first name in the salutation when chosen (SM-11).
  List<GeneratedEmail> _personalise(List<GeneratedEmail> emails, String recipientName) {
    final name = recipientName.trim();
    if (state.greeting != MailGreeting.firstName || name.isEmpty) return List.unmodifiable(emails);
    final salutation = RegExp(r'^\s*(Dear|Hi|Hello)\b[^\n]*', caseSensitive: false);
    return List.unmodifiable(emails.map((e) {
      final m = salutation.firstMatch(e.text);
      if (m == null) return GeneratedEmail(e.tone, 'Dear $name,\n\n${e.text.trimLeft()}');
      return GeneratedEmail(e.tone, e.text.replaceRange(m.start, m.end, 'Dear $name,'));
    }));
  }
}

/// Saved drafts for the signed-in user (SM-08). Independent of generation.
class DraftsState extends Equatable {
  final bool loading;
  final List<MailDraft> drafts;
  final String? error;
  final Set<String> deleting;
  const DraftsState({this.loading = true, this.drafts = const [], this.error, this.deleting = const {}});

  DraftsState copyWith({bool? loading, List<MailDraft>? drafts, String? Function()? error, Set<String>? deleting}) => DraftsState(
        loading: loading ?? this.loading,
        drafts: drafts ?? this.drafts,
        error: error == null ? this.error : error(),
        deleting: deleting ?? this.deleting,
      );

  @override
  List<Object?> get props => [loading, drafts, error, deleting];
}

class DraftsCubit extends Cubit<DraftsState> {
  final MailRepository repo;
  final String uid;
  DraftsCubit(this.repo, this.uid) : super(const DraftsState()) {
    _listen();
  }

  StreamSubscription<List<MailDraft>>? _sub;

  void _listen() {
    _sub?.cancel();
    _sub = repo.drafts(uid).listen(
          (list) => emit(state.copyWith(loading: false, drafts: List.unmodifiable(list), error: () => null)),
          onError: (Object e) => emit(state.copyWith(loading: false, error: () => errorText(e))),
        );
  }

  void retry() {
    emit(state.copyWith(loading: true, error: () => null));
    _listen();
  }

  Future<void> delete(String id) async {
    emit(state.copyWith(deleting: {...state.deleting, id}));
    try {
      await repo.deleteDraft(uid, id);
    } finally {
      emit(state.copyWith(deleting: {...state.deleting}..remove(id)));
    }
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
