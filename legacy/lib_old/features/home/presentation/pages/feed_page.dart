import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/widgets/shimmer_loader.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/services/localization_service.dart';
import '../bloc/feed_bloc.dart';

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final ScrollController _scrollController = ScrollController();
  final _commentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<FeedBloc>().add(const FeedLoadRequested());
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      context.read<FeedBloc>().add(FeedLoadMoreRequested());
    }
  }

  void _showCommentsBottomSheet(BuildContext context, String postId) {
    context.read<FeedBloc>().add(FeedCommentsFetchRequested(postId));
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.6,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Top notch drag indicator
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  LocalizationService.instance.translate('Comments'),
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Divider(),
                Expanded(
                  child: BlocBuilder<FeedBloc, FeedState>(
                    builder: (context, state) {
                      if (state is FeedCommentsLoaded && state.postId == postId) {
                        if (state.comments.isEmpty) {
                          return Center(
                            child: Text(
                              LocalizationService.instance.translate('No comments yet. Say something!'),
                            ),
                          );
                        }
                        return ListView.builder(
                          itemCount: state.comments.length,
                          itemBuilder: (context, idx) {
                            final comment = state.comments[idx];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8.0),
                              key: ValueKey(comment.id),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundImage: NetworkImage(comment.userProfilePic),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              comment.userName,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              DateFormat.yMMMd().format(comment.createdAt),
                                              style: TextStyle(color: Colors.grey[500], fontSize: 11),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(comment.text, style: const TextStyle(fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      }
                      return ShimmerLoader.listSkeleton();
                    },
                  ),
                ),
                const Divider(),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _commentController,
                        decoration: InputDecoration(
                          hintText: LocalizationService.instance.translate('Write a comment...'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.send_rounded, color: AppTheme.primarySkyBlue),
                      onPressed: () {
                        if (_commentController.text.trim().isNotEmpty) {
                          context.read<FeedBloc>().add(
                                FeedCommentAdded(postId, _commentController.text.trim()),
                              );
                          _commentController.clear();
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseService.instance.currentUser;
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: BlocBuilder<FeedBloc, FeedState>(
        buildWhen: (prev, curr) => curr is FeedLoading || curr is FeedLoaded || curr is FeedError,
        builder: (context, state) {
          if (state is FeedLoading) {
            return ShimmerLoader.feedSkeleton();
          }

          if (state is FeedError) {
            return ErrorView(
              message: state.message,
              onRetry: () => context.read<FeedBloc>().add(const FeedLoadRequested(isRefresh: true)),
            );
          }

          if (state is FeedLoaded) {
            final posts = state.posts;

            if (posts.isEmpty) {
              return EmptyState(
                icon: Icons.post_add_rounded,
                title: 'No Posts Yet',
                description: 'Be the first to share a photo, meme, or message with your circle!',
                actionLabel: 'Create Post',
                onAction: () => Navigator.pushNamed(context, AppRoutes.createPost),
              );
            }

            return RefreshIndicator(
              onRefresh: () async {
                context.read<FeedBloc>().add(const FeedLoadRequested(isRefresh: true));
              },
              child: ListView.builder(
                controller: _scrollController,
                itemCount: posts.length + (state.hasReachedMax ? 0 : 1),
                itemBuilder: (context, index) {
                  if (index >= posts.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16.0),
                      child: Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primarySkyBlue),
                        ),
                      ),
                    );
                  }

                  final post = posts[index];
                  final hasLiked = post.likes.contains(currentUser?.uid);

                  return Card(
                    key: ValueKey(post.id),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // User header
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundImage: NetworkImage(post.userProfilePic),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      post.userName,
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      DateFormat.yMMMd().format(post.createdAt),
                                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert_rounded),
                                onSelected: (val) {
                                  if (val == 'delete') {
                                    context.read<FeedBloc>().add(FeedDeleteRequested(post.id));
                                  } else if (val == 'report') {
                                    context.read<FeedBloc>().add(FeedReportRequested(post.id));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Post reported successfully.')),
                                    );
                                  }
                                },
                                itemBuilder: (context) => [
                                  if (post.userId == currentUser?.uid)
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(Icons.delete_outline_rounded, color: Colors.red),
                                          SizedBox(width: 8),
                                          Text('Delete'),
                                        ],
                                      ),
                                    ),
                                  const PopupMenuItem(
                                    value: 'report',
                                    child: Row(
                                      children: [
                                        Icon(Icons.report_gmailerrorred_rounded, color: Colors.orange),
                                        SizedBox(width: 8),
                                        Text('Report'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Text Content
                          if (post.text.isNotEmpty) ...[
                            Text(
                              post.text,
                              style: const TextStyle(fontSize: 15, height: 1.4),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Image Content
                          if (post.imageUrl != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                post.imageUrl!,
                                width: double.infinity,
                                height: 200,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  color: Colors.grey[200],
                                  height: 200,
                                  child: const Center(child: Icon(Icons.broken_image_rounded)),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Video Content
                          if (post.videoUrl != null) ...[
                            SimulatedVideoPlayer(videoUrl: post.videoUrl!),
                            const SizedBox(height: 12),
                          ],

                          // Actions buttons bar
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Like
                              TextButton.icon(
                                onPressed: () {
                                  context.read<FeedBloc>().add(FeedLikeToggled(post.id));
                                },
                                icon: Icon(
                                  hasLiked ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
                                  color: hasLiked ? Colors.red : AppTheme.textSecondary,
                                ),
                                label: Text(
                                  '${post.likes.length}',
                                  style: const TextStyle(color: AppTheme.textSecondary),
                                ),
                              ),

                              // Comment
                              TextButton.icon(
                                onPressed: () => _showCommentsBottomSheet(context, post.id),
                                icon: const Icon(Icons.chat_bubble_outline_rounded, color: AppTheme.textSecondary),
                                label: Text(
                                  '${post.commentsCount}',
                                  style: const TextStyle(color: AppTheme.textSecondary),
                                ),
                              ),

                              // Share
                              IconButton(
                                icon: const Icon(Icons.share_outlined, color: AppTheme.textSecondary),
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Link copied to clipboard! Share it anywhere.')),
                                  );
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          }

          return const SizedBox();
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.primarySkyBlue,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: () => Navigator.pushNamed(context, AppRoutes.createPost),
        child: const Icon(Icons.add_photo_alternate_rounded, size: 28),
      ),
    );
  }
}

class SimulatedVideoPlayer extends StatefulWidget {
  final String videoUrl;
  const SimulatedVideoPlayer({super.key, required this.videoUrl});

  @override
  State<SimulatedVideoPlayer> createState() => _SimulatedVideoPlayerState();
}

class _SimulatedVideoPlayerState extends State<SimulatedVideoPlayer> {
  bool _isPlaying = false;
  double _playbackProgress = 0.35;
  bool _isMuted = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 220,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Dark gradient backdrop representing video
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1F1C2C), Color(0xFF928DAB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Center(
                child: Opacity(
                  opacity: 0.15,
                  child: Icon(Icons.video_library_rounded, size: 120, color: Colors.white),
                ),
              ),
            ),
            
            // Nice text overlay to represent the content
            Positioned(
              top: 20,
              left: 20,
              right: 20,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.video_camera_back_rounded, color: AppTheme.primarySkyBlue, size: 12),
                        SizedBox(width: 4),
                        Text('MP4', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Big Center Play/Pause button
            GestureDetector(
              onTap: () {
                setState(() {
                  _isPlaying = !_isPlaying;
                });
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24, width: 1.5),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    key: ValueKey<bool>(_isPlaying),
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              ),
            ),

            // Media control bar at bottom
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                color: Colors.black.withOpacity(0.7),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Timeline bar
                    Row(
                      children: [
                        Text(
                          _formatDuration((_playbackProgress * 45).toInt()),
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3.0,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.0),
                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12.0),
                              activeTrackColor: AppTheme.primarySkyBlue,
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.white,
                            ),
                            child: Slider(
                              value: _playbackProgress,
                              onChanged: (val) {
                                setState(() {
                                  _playbackProgress = val;
                                });
                              },
                            ),
                          ),
                        ),
                        const Text(
                          '00:45',
                          style: TextStyle(color: Colors.white30, fontSize: 11),
                        ),
                      ],
                    ),
                    
                    // Button controls row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 20),
                              onPressed: () {
                                setState(() {
                                  _isPlaying = !_isPlaying;
                                });
                              },
                              constraints: const BoxConstraints(),
                              padding: EdgeInsets.zero,
                            ),
                            const SizedBox(width: 16),
                            IconButton(
                              icon: Icon(_isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 20),
                              onPressed: () {
                                setState(() {
                                  _isMuted = !_isMuted;
                                });
                              },
                              constraints: const BoxConstraints(),
                              padding: EdgeInsets.zero,
                            ),
                          ],
                        ),
                        if (_isPlaying)
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppTheme.errorRed,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'PLAYING',
                                style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
