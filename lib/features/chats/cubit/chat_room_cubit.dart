import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/session/session_cubit.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

/// A message this device is sending or failed to send (MS-06). It stays in
/// the list until the matching server message arrives.
class OutgoingMessage extends Equatable {
  final String localId;
  final MessageType type;
  final String text;
  final XFile? file;
  final SendState sendState;

  /// Upload progress from 0 to 1 for images, null otherwise.
  final double? progress;
  final DateTime createdAt;

  /// Server message ids that existed when the send started, so the matching
  /// new message can be recognised.
  final Set<String> before;

  const OutgoingMessage({
    required this.localId,
    required this.type,
    this.text = '',
    this.file,
    this.sendState = SendState.pending,
    this.progress,
    required this.createdAt,
    this.before = const {},
  });

  OutgoingMessage copyWith({SendState? sendState, double? progress, bool clearProgress = false, Set<String>? before}) =>
      OutgoingMessage(
        localId: localId,
        type: type,
        text: text,
        file: file,
        sendState: sendState ?? this.sendState,
        progress: clearProgress ? null : (progress ?? this.progress),
        createdAt: createdAt,
        before: before ?? this.before,
      );

  ChatMessage toMessage(String me) => ChatMessage(
        id: localId,
        senderId: me,
        type: type,
        text: text,
        createdAt: createdAt,
        sendState: sendState,
      );

  @override
  List<Object?> get props => [localId, sendState, progress, before];
}

enum ChatRoomStatus { loading, ready, error }

class ChatRoomState extends Equatable {
  final ChatRoomStatus status;
  final List<ChatMessage> messages;
  final List<OutgoingMessage> outgoing;
  final PublicProfile? other;
  final String? error;
  final bool startingCall;

  const ChatRoomState({
    this.status = ChatRoomStatus.loading,
    this.messages = const [],
    this.outgoing = const [],
    this.other,
    this.error,
    this.startingCall = false,
  });

  ChatRoomState copyWith({
    ChatRoomStatus? status,
    List<ChatMessage>? messages,
    List<OutgoingMessage>? outgoing,
    PublicProfile? other,
    String? error,
    bool? startingCall,
  }) =>
      ChatRoomState(
        status: status ?? this.status,
        messages: messages ?? this.messages,
        outgoing: outgoing ?? this.outgoing,
        other: other ?? this.other,
        error: error ?? this.error,
        startingCall: startingCall ?? this.startingCall,
      );

  @override
  List<Object?> get props => [status, messages, outgoing, other, error, startingCall];
}

class ChatRoomCubit extends Cubit<ChatRoomState> {
  final ChatRepository chat;
  final ProfileRepository profiles;
  final MediaRepository media;
  final CallRepository calls;
  final String chatId;
  final String otherUid;
  final String me;

  StreamSubscription<List<ChatMessage>>? _messagesSub;
  StreamSubscription<PublicProfile?>? _profileSub;
  final Set<String> _seenRequested = {};
  int _localSeq = 0;

  ChatRoomCubit({
    required this.chat,
    required this.profiles,
    required this.media,
    required this.calls,
    required this.chatId,
    required this.otherUid,
    required this.me,
  }) : super(const ChatRoomState()) {
    _profileSub = profiles.watchProfile(otherUid).listen((p) {
      if (p != null) emit(state.copyWith(other: p));
    }, onError: (_) {});
    _subscribe();
  }

  void _subscribe() {
    _messagesSub?.cancel();
    _messagesSub = chat.messages(chatId).listen(_onMessages, onError: (Object e) {
      emit(state.copyWith(status: ChatRoomStatus.error, error: errorText(e)));
    });
  }

  /// Re-opens the message stream after an error.
  void retryLoad() {
    emit(state.copyWith(status: ChatRoomStatus.loading));
    _subscribe();
  }

  void _onMessages(List<ChatMessage> list) {
    final matched = _matchOutgoing(list, state.outgoing);
    final outgoing = List<OutgoingMessage>.unmodifiable(state.outgoing.where((o) => !matched.contains(o.localId)));
    emit(state.copyWith(status: ChatRoomStatus.ready, messages: List.unmodifiable(list), outgoing: outgoing));
    _markSeen(list);
  }

  /// Local ids of outgoing messages that now exist on the server. Each server
  /// message matches at most one outgoing message.
  Set<String> _matchOutgoing(List<ChatMessage> server, List<OutgoingMessage> outgoing) {
    final used = <String>{};
    final matched = <String>{};
    for (final o in outgoing) {
      for (final m in server) {
        if (used.contains(m.id) || o.before.contains(m.id)) continue;
        if (m.senderId != me || m.type != o.type) continue;
        if (o.type != MessageType.image && m.text != o.text) continue;
        used.add(m.id);
        matched.add(o.localId);
        break;
      }
    }
    return matched;
  }

  /// Marks received unseen messages seen in one call per snapshot (MS-07).
  void _markSeen(List<ChatMessage> list) {
    final ids = list
        .where((m) => m.senderId != me && !m.seen && m.sendState == SendState.sent && !_seenRequested.contains(m.id))
        .map((m) => m.id)
        .toList();
    if (ids.isEmpty) return;
    _seenRequested.addAll(ids);
    chat.markSeen(chatId, ids).catchError((_) {
      // Allow a later snapshot to try again.
      _seenRequested.removeAll(ids);
    });
  }

  /// Server messages followed by local ones still on their way, oldest first.
  List<ChatMessage> get visibleMessages {
    final matched = _matchOutgoing(state.messages, state.outgoing);
    return [
      ...state.messages,
      ...state.outgoing.where((o) => !matched.contains(o.localId)).map((o) => o.toMessage(me)),
    ];
  }

  OutgoingMessage? outgoingFor(String localId) {
    for (final o in state.outgoing) {
      if (o.localId == localId) return o;
    }
    return null;
  }

  String _nextLocalId() => 'local-${DateTime.now().microsecondsSinceEpoch}-${_localSeq++}';

  void _replace(String localId, OutgoingMessage Function(OutgoingMessage o) f) {
    if (isClosed) return;
    emit(state.copyWith(
      outgoing: List.unmodifiable(state.outgoing.map((o) => o.localId == localId ? f(o) : o)),
    ));
  }

  Set<String> get _currentIds => state.messages.map((m) => m.id).toSet();

  /// Sends a text message. Returns an error message on failure; the message
  /// then stays in the list with a retry action.
  Future<String?> sendText(String text) async {
    final t = text.trim();
    if (t.isEmpty) return null;
    final o = OutgoingMessage(
      localId: _nextLocalId(),
      type: MessageType.text,
      text: t,
      createdAt: DateTime.now(),
      before: _currentIds,
    );
    emit(state.copyWith(outgoing: List.unmodifiable([...state.outgoing, o])));
    return _deliver(o);
  }

  /// Picks an image and sends it with upload progress.
  Future<String?> pickAndSendImage() async {
    final XFile? file;
    try {
      file = await media.pickImage();
    } catch (e) {
      return errorText(e);
    }
    if (file == null || isClosed) return null;
    final o = OutgoingMessage(
      localId: _nextLocalId(),
      type: MessageType.image,
      file: file,
      progress: 0,
      createdAt: DateTime.now(),
      before: _currentIds,
    );
    emit(state.copyWith(outgoing: List.unmodifiable([...state.outgoing, o])));
    return _deliver(o);
  }

  /// Sends a failed message again.
  Future<String?> retry(String localId) async {
    final o = outgoingFor(localId);
    if (o == null || o.sendState != SendState.failed) return null;
    final next = o.copyWith(
      sendState: SendState.pending,
      progress: o.type == MessageType.image ? 0 : null,
      before: _currentIds,
    );
    _replace(localId, (_) => next);
    return _deliver(next);
  }

  Future<String?> _deliver(OutgoingMessage o) async {
    try {
      if (o.type == MessageType.image) {
        await chat.sendImage(chatId, o.file!, onProgress: (p) {
          _replace(o.localId, (x) => x.copyWith(progress: p.clamp(0, 1).toDouble()));
        });
      } else {
        await chat.sendText(chatId, o.text, type: o.type);
      }
      _replace(o.localId, (x) => x.copyWith(sendState: SendState.sent, clearProgress: true));
      return null;
    } catch (e) {
      _replace(o.localId, (x) => x.copyWith(sendState: SendState.failed, clearProgress: true));
      return errorText(e);
    }
  }

  /// Starts a call to the other participant (CL-02). Throws on failure.
  Future<CallSession> startCall(PublicProfile myProfile, {required bool isVideo}) async {
    emit(state.copyWith(startingCall: true));
    try {
      return await calls.startCall(me: myProfile, calleeId: otherUid, chatId: chatId, isVideo: isVideo);
    } finally {
      if (!isClosed) emit(state.copyWith(startingCall: false));
    }
  }

  @override
  Future<void> close() {
    _messagesSub?.cancel();
    _profileSub?.cancel();
    return super.close();
  }
}
