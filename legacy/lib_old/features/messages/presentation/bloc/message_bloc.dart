import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/services/firebase_service.dart';

// ==========================================
// EVENTS
// ==========================================
abstract class MessageEvent extends Equatable {
  const MessageEvent();
  @override
  List<Object?> get props => [];
}

class MessageLoadChatsRequested extends MessageEvent {}

class MessageLoadRoomRequested extends MessageEvent {
  final String chatId;
  const MessageLoadRoomRequested(this.chatId);
  @override
  List<Object?> get props => [chatId];
}

class MessageSendRequested extends MessageEvent {
  final String chatId;
  final String text;
  final String? emoji;
  final File? image;

  const MessageSendRequested({
    required this.chatId,
    required this.text,
    this.emoji,
    this.image,
  });

  @override
  List<Object?> get props => [chatId, text, emoji, image];
}

class MessageRequestsLoadRequested extends MessageEvent {}

class MessageFriendRequestRespondRequested extends MessageEvent {
  final String requestId;
  final bool accept;
  const MessageFriendRequestRespondRequested({required this.requestId, required this.accept});
  @override
  List<Object?> get props => [requestId, accept];
}

class MessageFriendAddRequested extends MessageEvent {
  final String emailOrUsername;
  const MessageFriendAddRequested(this.emailOrUsername);
  @override
  List<Object?> get props => [emailOrUsername];
}

// ==========================================
// STATES
// ==========================================
abstract class MessageState extends Equatable {
  const MessageState();
  @override
  List<Object?> get props => [];
}

class MessageInitial extends MessageState {}

class MessageLoading extends MessageState {}

class MessageChatsLoaded extends MessageState {
  final List<Chat> chats;
  const MessageChatsLoaded(this.chats);
  @override
  List<Object?> get props => [chats];
}

class MessageRoomLoaded extends MessageState {
  final List<Message> messages;
  const MessageRoomLoaded(this.messages);
  @override
  List<Object?> get props => [messages];
}

class MessageRequestsLoaded extends MessageState {
  final List<FriendRequest> requests;
  const MessageRequestsLoaded(this.requests);
  @override
  List<Object?> get props => [requests];
}

class MessageActionSuccess extends MessageState {
  final String actionType;
  const MessageActionSuccess(this.actionType);
  @override
  List<Object?> get props => [actionType];
}

class MessageError extends MessageState {
  final String message;
  const MessageError(this.message);
  @override
  List<Object?> get props => [message];
}

// ==========================================
// BLOC
// ==========================================
class MessageBloc extends Bloc<MessageEvent, MessageState> {
  final FirebaseService _service = FirebaseService.instance;

  MessageBloc() : super(MessageInitial()) {
    on<MessageLoadChatsRequested>(_onLoadChatsRequested);
    on<MessageLoadRoomRequested>(_onLoadRoomRequested);
    on<MessageSendRequested>(_onSendRequested);
    on<MessageRequestsLoadRequested>(_onRequestsLoadRequested);
    on<MessageFriendRequestRespondRequested>(_onFriendRequestRespondRequested);
    on<MessageFriendAddRequested>(_onFriendAddRequested);
  }

  Future<void> _onLoadChatsRequested(MessageLoadChatsRequested event, Emitter<MessageState> emit) async {
    emit(MessageLoading());
    try {
      // Stream subscription helper - we can fetch active snap list directly for state
      final chats = await _service.getChatsStream().first;
      emit(MessageChatsLoaded(chats));
    } catch (e) {
      emit(MessageError(e.toString()));
    }
  }

  Future<void> _onLoadRoomRequested(MessageLoadRoomRequested event, Emitter<MessageState> emit) async {
    emit(MessageLoading());
    try {
      final list = await _service.getMessagesStream(event.chatId).first;
      emit(MessageRoomLoaded(list));
    } catch (e) {
      emit(MessageError(e.toString()));
    }
  }

  Future<void> _onSendRequested(MessageSendRequested event, Emitter<MessageState> emit) async {
    try {
      await _service.sendMessage(
        event.chatId,
        event.text,
        emoji: event.emoji,
        imageFile: event.image,
      );
      // Room state is updated via UI streams, but we dispatch action success
      emit(const MessageActionSuccess('send'));
    } catch (e) {
      emit(MessageError(e.toString()));
    }
  }

  Future<void> _onRequestsLoadRequested(MessageRequestsLoadRequested event, Emitter<MessageState> emit) async {
    emit(MessageLoading());
    try {
      final list = await _service.getFriendRequestsStream().first;
      emit(MessageRequestsLoaded(list));
    } catch (e) {
      emit(MessageError(e.toString()));
    }
  }

  Future<void> _onFriendRequestRespondRequested(MessageFriendRequestRespondRequested event, Emitter<MessageState> emit) async {
    emit(MessageLoading());
    try {
      await _service.respondToFriendRequest(event.requestId, event.accept);
      emit(const MessageActionSuccess('respond'));
      final list = await _service.getFriendRequestsStream().first;
      emit(MessageRequestsLoaded(list));
    } catch (e) {
      emit(MessageError(e.toString()));
    }
  }

  Future<void> _onFriendAddRequested(MessageFriendAddRequested event, Emitter<MessageState> emit) async {
    emit(MessageLoading());
    try {
      await _service.sendFriendRequest(event.emailOrUsername);
      emit(const MessageActionSuccess('add_friend'));
    } catch (e) {
      emit(MessageError(e.toString().replaceAll("Exception: ", "")));
    }
  }
}
