import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/services/firebase_service.dart';

// ==========================================
// EVENTS
// ==========================================
abstract class GroupEvent extends Equatable {
  const GroupEvent();
  @override
  List<Object?> get props => [];
}

class GroupLoadRequested extends GroupEvent {}

class GroupCreateRequested extends GroupEvent {
  final String name;
  final String type;
  const GroupCreateRequested({required this.name, required this.type});
  @override
  List<Object?> get props => [name, type];
}

class GroupInviteUserRequested extends GroupEvent {
  final String groupId;
  final String emailOrUsername;
  const GroupInviteUserRequested({required this.groupId, required this.emailOrUsername});
  @override
  List<Object?> get props => [groupId, emailOrUsername];
}

class GroupAnnouncementAdded extends GroupEvent {
  final String groupId;
  final String title;
  final String content;
  final String? imageUrl;
  final String? videoUrl;

  const GroupAnnouncementAdded({
    required this.groupId,
    required this.title,
    required this.content,
    this.imageUrl,
    this.videoUrl,
  });

  @override
  List<Object?> get props => [groupId, title, content, imageUrl, videoUrl];
}

class GroupPollsFetchRequested extends GroupEvent {
  final String groupId;
  const GroupPollsFetchRequested(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class GroupPollCreateRequested extends GroupEvent {
  final String groupId;
  final String question;
  final String type;
  final List<String> options;
  final String? imageUrl;

  const GroupPollCreateRequested({
    required this.groupId,
    required this.question,
    required this.type,
    required this.options,
    this.imageUrl,
  });

  @override
  List<Object?> get props => [groupId, question, type, options, imageUrl];
}

class GroupPollVoteRequested extends GroupEvent {
  final String pollId;
  final String option;
  const GroupPollVoteRequested({required this.pollId, required this.option});
  @override
  List<Object?> get props => [pollId, option];
}

// ==========================================
// STATES
// ==========================================
abstract class GroupState extends Equatable {
  const GroupState();
  @override
  List<Object?> get props => [];
}

class GroupInitial extends GroupState {}

class GroupLoading extends GroupState {}

class GroupsLoaded extends GroupState {
  final List<Group> groups;
  const GroupsLoaded(this.groups);
  @override
  List<Object?> get props => [groups];
}

class GroupActionInProgress extends GroupState {}

class GroupActionSuccess extends GroupState {
  final String actionType;
  final dynamic result;
  const GroupActionSuccess(this.actionType, {this.result});
  @override
  List<Object?> get props => [actionType, result];
}

class GroupPollsLoaded extends GroupState {
  final String groupId;
  final List<Poll> polls;
  const GroupPollsLoaded(this.groupId, this.polls);
  @override
  List<Object?> get props => [groupId, polls];
}

class GroupError extends GroupState {
  final String message;
  const GroupError(this.message);
  @override
  List<Object?> get props => [message];
}

// ==========================================
// BLOC
// ==========================================
class GroupBloc extends Bloc<GroupEvent, GroupState> {
  final FirebaseService _service = FirebaseService.instance;

  GroupBloc() : super(GroupInitial()) {
    on<GroupLoadRequested>(_onLoadRequested);
    on<GroupCreateRequested>(_onCreateRequested);
    on<GroupInviteUserRequested>(_onInviteUserRequested);
    on<GroupAnnouncementAdded>(_onAnnouncementAdded);
    on<GroupPollsFetchRequested>(_onPollsFetchRequested);
    on<GroupPollCreateRequested>(_onPollCreateRequested);
    on<GroupPollVoteRequested>(_onPollVoteRequested);
  }

  Future<void> _onLoadRequested(GroupLoadRequested event, Emitter<GroupState> emit) async {
    emit(GroupLoading());
    try {
      final list = await _service.fetchGroups();
      emit(GroupsLoaded(list));
    } catch (e) {
      emit(GroupError(e.toString()));
    }
  }

  Future<void> _onCreateRequested(GroupCreateRequested event, Emitter<GroupState> emit) async {
    emit(GroupActionInProgress());
    try {
      final group = await _service.createGroup(event.name, event.type);
      emit(GroupActionSuccess('create', result: group));
      final list = await _service.fetchGroups();
      emit(GroupsLoaded(list));
    } catch (e) {
      emit(GroupError(e.toString()));
    }
  }

  Future<void> _onInviteUserRequested(GroupInviteUserRequested event, Emitter<GroupState> emit) async {
    emit(GroupActionInProgress());
    try {
      await _service.inviteUserToGroup(event.groupId, event.emailOrUsername);
      emit(const GroupActionSuccess('invite'));
    } catch (e) {
      emit(GroupError(e.toString().replaceAll("Exception: ", "")));
    }
  }

  Future<void> _onAnnouncementAdded(GroupAnnouncementAdded event, Emitter<GroupState> emit) async {
    emit(GroupActionInProgress());
    try {
      final ann = await _service.addAnnouncement(
        groupId: event.groupId,
        title: event.title,
        content: event.content,
        imageUrl: event.imageUrl,
        videoUrl: event.videoUrl,
      );
      emit(GroupActionSuccess('announcement', result: ann));
    } catch (e) {
      emit(GroupError(e.toString()));
    }
  }

  Future<void> _onPollsFetchRequested(GroupPollsFetchRequested event, Emitter<GroupState> emit) async {
    emit(GroupLoading());
    try {
      final polls = await _service.fetchPolls(event.groupId);
      emit(GroupPollsLoaded(event.groupId, polls));
    } catch (e) {
      emit(GroupError(e.toString()));
    }
  }

  Future<void> _onPollCreateRequested(GroupPollCreateRequested event, Emitter<GroupState> emit) async {
    emit(GroupActionInProgress());
    try {
      final poll = await _service.createPoll(
        groupId: event.groupId,
        question: event.question,
        type: event.type,
        options: event.options,
        imageUrl: event.imageUrl,
      );
      emit(GroupActionSuccess('create_poll', result: poll));
      final polls = await _service.fetchPolls(event.groupId);
      emit(GroupPollsLoaded(event.groupId, polls));
    } catch (e) {
      emit(GroupError(e.toString()));
    }
  }

  Future<void> _onPollVoteRequested(GroupPollVoteRequested event, Emitter<GroupState> emit) async {
    try {
      final poll = await _service.voteInPoll(event.pollId, event.option);
      emit(GroupActionSuccess('vote_poll', result: poll));
      final polls = await _service.fetchPolls(poll.groupId);
      emit(GroupPollsLoaded(poll.groupId, polls));
    } catch (e) {
      emit(GroupError(e.toString().replaceAll("Exception: ", "")));
    }
  }
}
