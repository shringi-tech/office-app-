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
import '../bloc/confession_bloc.dart';

class ConfessionsPage extends StatefulWidget {
  const ConfessionsPage({super.key});

  @override
  State<ConfessionsPage> createState() => _ConfessionsPageState();
}

class _ConfessionsPageState extends State<ConfessionsPage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    context.read<ConfessionBloc>().add(const ConfessionLoadRequested());
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      context.read<ConfessionBloc>().add(ConfessionLoadMoreRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = FirebaseService.instance.currentUser;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: BlocConsumer<ConfessionBloc, ConfessionState>(
        listener: (context, state) {
          if (state is ConfessionActionSuccess) {
            final type = state.actionType;
            if (type == 'report') {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Confession reported. Safe environment filters updated.')),
              );
            } else if (type == 'block') {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('User blocked. You will no longer see confessions from this user.')),
              );
            }
          }
        },
        buildWhen: (prev, curr) => curr is ConfessionLoading || curr is ConfessionLoaded || curr is ConfessionError,
        builder: (context, state) {
          if (state is ConfessionLoading) {
            return ShimmerLoader.feedSkeleton();
          }

          if (state is ConfessionError) {
            return ErrorView(
              message: state.message,
              onRetry: () => context.read<ConfessionBloc>().add(const ConfessionLoadRequested(isRefresh: true)),
            );
          }

          if (state is ConfessionLoaded) {
            final confessions = state.confessions;

            if (confessions.isEmpty) {
              return EmptyState(
                icon: Icons.theater_comedy_rounded,
                title: 'No Confessions Yet',
                description: 'Feeling stressed? Vent out your feelings anonymously with 100% security.',
                actionLabel: 'Write a Confession',
                onAction: () => Navigator.pushNamed(context, AppRoutes.createConfession),
              );
            }

            return RefreshIndicator(
              onRefresh: () async {
                context.read<ConfessionBloc>().add(const ConfessionLoadRequested(isRefresh: true));
              },
              child: ListView.builder(
                controller: _scrollController,
                itemCount: confessions.length + (state.hasReachedMax ? 0 : 1),
                itemBuilder: (context, index) {
                  if (index >= confessions.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16.0),
                      child: Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primarySkyBlue),
                        ),
                      ),
                    );
                  }

                  final confession = confessions[index];

                  return Card(
                    key: ValueKey(confession.id),
                    margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: Colors.grey[200]!, width: 1),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Row Anon Header
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: Colors.grey[100],
                                backgroundImage: NetworkImage(confession.avatarUrl),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Anonymous 🎭',
                                      style: TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      DateFormat.yMMMd().format(confession.createdAt),
                                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert_rounded),
                                onSelected: (val) {
                                  if (val == 'delete') {
                                    context.read<ConfessionBloc>().add(ConfessionReportRequested(confession.id));
                                    // For mock demo, if post owner delete is requested
                                    FirebaseService.instance.deleteConfession(confession.id);
                                    context.read<ConfessionBloc>().add(const ConfessionLoadRequested(isRefresh: true));
                                  } else if (val == 'report') {
                                    context.read<ConfessionBloc>().add(ConfessionReportRequested(confession.id));
                                  } else if (val == 'block') {
                                    context.read<ConfessionBloc>().add(ConfessionBlockUserRequested(confession.anonymousPosterId));
                                  }
                                },
                                itemBuilder: (context) => [
                                  if (confession.anonymousPosterId == user?.uid)
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(Icons.delete_outline_rounded, color: Colors.red),
                                          SizedBox(width: 8),
                                          Text('Delete My Vent'),
                                        ],
                                      ),
                                    ),
                                  const PopupMenuItem(
                                    value: 'report',
                                    child: Row(
                                      children: [
                                        Icon(Icons.report_gmailerrorred_rounded, color: Colors.orange),
                                        SizedBox(width: 8),
                                        Text('Report Vent'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'block',
                                    child: Row(
                                      children: [
                                        Icon(Icons.block_flipped, color: Colors.redAccent),
                                        SizedBox(width: 8),
                                        Text('Block Poster'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Vent Text
                          Text(
                            confession.text,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontSize: 15,
                              height: 1.4,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Reactions Bar & Comments Button
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[500]!.withOpacity(0.05),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                                    children: ['😂', '😢', '💀', '🤝', '🔥'].map((emoji) {
                                      final count = confession.reactions[emoji] ?? 0;
                                      return InkWell(
                                        onTap: () {
                                          context.read<ConfessionBloc>().add(
                                                ConfessionReactRequested(
                                                  confessionId: confession.id,
                                                  emoji: emoji,
                                                ),
                                              );
                                        },
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                          child: Row(
                                            children: [
                                              Text(emoji, style: const TextStyle(fontSize: 16)),
                                              const SizedBox(width: 4),
                                              Text(
                                                '$count',
                                                style: theme.textTheme.labelMedium?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () => _showConfessionComments(context, confession.id),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: AppTheme.secondaryLightGreen.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.mode_comment_outlined,
                                        size: 16,
                                        color: AppTheme.secondaryLightGreen,
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'Reply',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: AppTheme.secondaryLightGreen,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
        backgroundColor: AppTheme.secondaryLightGreen,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: () => Navigator.pushNamed(context, AppRoutes.createConfession),
        child: const Icon(Icons.theater_comedy_rounded, size: 28),
      ),
    );
  }

  void _showConfessionComments(BuildContext context, String confessionId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ConfessionCommentsBottomSheet(confessionId: confessionId),
    );
  }
}

class ConfessionCommentsBottomSheet extends StatefulWidget {
  final String confessionId;
  const ConfessionCommentsBottomSheet({super.key, required this.confessionId});

  @override
  State<ConfessionCommentsBottomSheet> createState() => _ConfessionCommentsBottomSheetState();
}

class _ConfessionCommentsBottomSheetState extends State<ConfessionCommentsBottomSheet> {
  final _commentController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Comment> _comments = [];
  bool _isLoading = true;
  bool _isPosting = false;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    try {
      final list = await FirebaseService.instance.fetchConfessionComments(widget.confessionId);
      if (mounted) {
        setState(() {
          _comments = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load comments: $e')),
        );
      }
    }
  }

  Future<void> _postComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isPosting = true;
    });

    try {
      final newComment = await FirebaseService.instance.addConfessionComment(widget.confessionId, text);
      if (mounted) {
        setState(() {
          _comments.add(newComment);
          _commentController.clear();
          _isPosting = false;
        });
        // Scroll to bottom
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isPosting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to post comment: $e'), backgroundColor: AppTheme.errorRed),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mediaQuery = MediaQuery.of(context);

    return Container(
      padding: EdgeInsets.only(
        bottom: mediaQuery.viewInsets.bottom,
      ),
      height: mediaQuery.size.height * 0.65,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag Handle
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Icon(Icons.theater_comedy_rounded, color: AppTheme.secondaryLightGreen),
                const SizedBox(width: 8),
                Text(
                  'Anonymous Comments 🎭',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_comments.length} replies',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(),

          // Comments List
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(AppTheme.secondaryLightGreen),
                    ),
                  )
                : _comments.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.forum_outlined, size: 48, color: Colors.grey[300]),
                            const SizedBox(height: 8),
                            const Text(
                              'No comments yet',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Be the first to reply anonymously!',
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _comments.length,
                        itemBuilder: (context, index) {
                          final comment = _comments[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: Colors.grey[100],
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
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            DateFormat.yMMMd().add_jm().format(comment.createdAt),
                                            style: TextStyle(
                                              color: Colors.grey[400],
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        comment.text,
                                        style: const TextStyle(fontSize: 14, height: 1.3),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
          
          // Input Box
          const Divider(height: 1),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: _commentController,
                        maxLines: null,
                        decoration: const InputDecoration(
                          hintText: 'Add an anonymous comment...',
                          border: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _isPosting ? null : _postComment,
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: AppTheme.secondaryLightGreen,
                      child: _isPosting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
