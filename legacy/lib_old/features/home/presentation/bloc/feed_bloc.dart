import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/services/firebase_service.dart';

// ==========================================
// EVENTS
// ==========================================
abstract class FeedEvent extends Equatable {
  const FeedEvent();
  @override
  List<Object?> get props => [];
}

class FeedLoadRequested extends FeedEvent {
  final bool isRefresh;
  const FeedLoadRequested({this.isRefresh = false});
  @override
  List<Object?> get props => [isRefresh];
}

class FeedLoadMoreRequested extends FeedEvent {}

class FeedCreatePostRequested extends FeedEvent {
  final String text;
  final File? image;
  final File? video;
  const FeedCreatePostRequested({required this.text, this.image, this.video});
  @override
  List<Object?> get props => [text, image, video];
}

class FeedLikeToggled extends FeedEvent {
  final String postId;
  const FeedLikeToggled(this.postId);
  @override
  List<Object?> get props => [postId];
}

class FeedDeleteRequested extends FeedEvent {
  final String postId;
  const FeedDeleteRequested(this.postId);
  @override
  List<Object?> get props => [postId];
}

class FeedReportRequested extends FeedEvent {
  final String postId;
  const FeedReportRequested(this.postId);
  @override
  List<Object?> get props => [postId];
}

class FeedCommentsFetchRequested extends FeedEvent {
  final String postId;
  const FeedCommentsFetchRequested(this.postId);
  @override
  List<Object?> get props => [postId];
}

class FeedCommentAdded extends FeedEvent {
  final String postId;
  final String text;
  const FeedCommentAdded(this.postId, this.text);
  @override
  List<Object?> get props => [postId, text];
}

// ==========================================
// STATES
// ==========================================
abstract class FeedState extends Equatable {
  const FeedState();
  @override
  List<Object?> get props => [];
}

class FeedInitial extends FeedState {}

class FeedLoading extends FeedState {}

class FeedLoaded extends FeedState {
  final List<Post> posts;
  final bool hasReachedMax;
  const FeedLoaded(this.posts, {this.hasReachedMax = false});
  @override
  List<Object?> get props => [posts, hasReachedMax];
}

class FeedActionInProgress extends FeedState {}

class FeedActionSuccess extends FeedState {
  final String actionType;
  final dynamic result;
  const FeedActionSuccess(this.actionType, {this.result});
  @override
  List<Object?> get props => [actionType, result];
}

class FeedCommentsLoaded extends FeedState {
  final String postId;
  final List<Comment> comments;
  const FeedCommentsLoaded(this.postId, this.comments);
  @override
  List<Object?> get props => [postId, comments];
}

class FeedError extends FeedState {
  final String message;
  const FeedError(this.message);
  @override
  List<Object?> get props => [message];
}

// ==========================================
// BLOC
// ==========================================
class FeedBloc extends Bloc<FeedEvent, FeedState> {
  final FirebaseService _service = FirebaseService.instance;
  List<Post> _currentPosts = [];
  bool _hasReachedMax = false;

  FeedBloc() : super(FeedInitial()) {
    on<FeedLoadRequested>(_onLoadRequested);
    on<FeedLoadMoreRequested>(_onLoadMoreRequested);
    on<FeedCreatePostRequested>(_onCreatePostRequested);
    on<FeedLikeToggled>(_onLikeToggled);
    on<FeedDeleteRequested>(_onDeleteRequested);
    on<FeedReportRequested>(_onReportRequested);
    on<FeedCommentsFetchRequested>(_onCommentsFetchRequested);
    on<FeedCommentAdded>(_onCommentAdded);
  }

  Future<void> _onLoadRequested(FeedLoadRequested event, Emitter<FeedState> emit) async {
    if (event.isRefresh) {
      _hasReachedMax = false;
      _currentPosts.clear();
    }
    
    if (_currentPosts.isEmpty) {
      emit(FeedLoading());
    }

    try {
      final posts = await _service.fetchPosts(limit: 10);
      _currentPosts = posts;
      _hasReachedMax = posts.length < 10;
      emit(FeedLoaded(List.from(_currentPosts), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(FeedError(e.toString()));
    }
  }

  Future<void> _onLoadMoreRequested(FeedLoadMoreRequested event, Emitter<FeedState> emit) async {
    if (_hasReachedMax || state is FeedLoading) return;

    try {
      final lastId = _currentPosts.isNotEmpty ? _currentPosts.last.id : null;
      final posts = await _service.fetchPosts(limit: 10, lastPostId: lastId);
      if (posts.isEmpty) {
        _hasReachedMax = true;
      } else {
        _currentPosts.addAll(posts);
        _hasReachedMax = posts.length < 10;
      }
      emit(FeedLoaded(List.from(_currentPosts), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(FeedError(e.toString()));
    }
  }

  Future<void> _onCreatePostRequested(FeedCreatePostRequested event, Emitter<FeedState> emit) async {
    emit(FeedActionInProgress());
    try {
      final post = await _service.createPost(
        text: event.text,
        imageFile: event.image,
        videoFile: event.video,
      );
      _currentPosts.insert(0, post);
      emit(FeedActionSuccess('create', result: post));
      emit(FeedLoaded(List.from(_currentPosts), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(FeedError(e.toString()));
    }
  }

  Future<void> _onLikeToggled(FeedLikeToggled event, Emitter<FeedState> emit) async {
    try {
      final updatedPost = await _service.toggleLikePost(event.postId);
      final index = _currentPosts.indexWhere((p) => p.id == event.postId);
      if (index != -1) {
        _currentPosts[index] = updatedPost;
      }
      emit(FeedLoaded(List.from(_currentPosts), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(FeedError(e.toString()));
    }
  }

  Future<void> _onDeleteRequested(FeedDeleteRequested event, Emitter<FeedState> emit) async {
    emit(FeedActionInProgress());
    try {
      await _service.deletePost(event.postId);
      _currentPosts.removeWhere((p) => p.id == event.postId);
      emit(FeedActionSuccess('delete'));
      emit(FeedLoaded(List.from(_currentPosts), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(FeedError(e.toString()));
    }
  }

  Future<void> _onReportRequested(FeedReportRequested event, Emitter<FeedState> emit) async {
    try {
      await _service.reportPost(event.postId);
      emit(FeedActionSuccess('report'));
    } catch (e) {
      emit(FeedError(e.toString()));
    }
  }

  Future<void> _onCommentsFetchRequested(FeedCommentsFetchRequested event, Emitter<FeedState> emit) async {
    try {
      final comments = await _service.fetchComments(event.postId);
      emit(FeedCommentsLoaded(event.postId, comments));
    } catch (e) {
      emit(FeedError(e.toString()));
    }
  }

  Future<void> _onCommentAdded(FeedCommentAdded event, Emitter<FeedState> emit) async {
    try {
      final comment = await _service.addComment(event.postId, event.text);
      
      // Update local comments counter in feed post list
      final index = _currentPosts.indexWhere((p) => p.id == event.postId);
      if (index != -1) {
        final post = _currentPosts[index];
        _currentPosts[index] = post.copyWith(commentsCount: post.commentsCount + 1);
      }
      
      final comments = await _service.fetchComments(event.postId);
      emit(FeedCommentsLoaded(event.postId, comments));
      emit(FeedLoaded(List.from(_currentPosts), hasReachedMax: _hasReachedMax));
    } catch (e) {
      emit(FeedError(e.toString()));
    }
  }
}
