import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../cubit/comments_cubit.dart';
import '../cubit/post_detail_cubit.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/post_card.dart';

/// One post with its comments inline (opened from notifications and profile
/// grids). Hidden or deleted posts show an empty state.
class PostDetailPage extends StatelessWidget {
  final String postId;
  const PostDetailPage({super.key, required this.postId});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (ctx) => PostDetailCubit(ctx.repos.feed, postId)),
        BlocProvider(create: (ctx) => CommentsCubit(ctx.repos.feed, postId)),
      ],
      child: const _PostDetailView(),
    );
  }
}

class _PostDetailView extends StatefulWidget {
  const _PostDetailView();

  @override
  State<_PostDetailView> createState() => _PostDetailViewState();
}

class _PostDetailViewState extends State<_PostDetailView> {
  final _scroll = ScrollController();
  final _commentsKey = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toComments() {
    final ctx = _commentsKey.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250), alignment: 0);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<PostDetailCubit>().state;
    final cubit = context.read<PostDetailCubit>();

    Widget body;
    switch (s.status) {
      case PostDetailStatus.loading:
        body = const OLLoadingList(count: 2, itemHeight: 160);
      case PostDetailStatus.error:
        body = SingleChildScrollView(
          child: OLErrorView(message: errorText(s.error ?? ''), onRetry: cubit.load),
        );
      case PostDetailStatus.notFound:
      case PostDetailStatus.deleted:
        body = SingleChildScrollView(
          child: OLEmptyState(
            icon: OLIcons.info,
            title: s.status == PostDetailStatus.deleted ? tr('Post deleted') : tr('Post not available'),
            message: s.status == PostDetailStatus.deleted
                ? tr('This post has been removed.')
                : tr('This post was deleted or hidden after reports, or you no longer have access to it.'),
            actionLabel: tr('Go back'),
            onAction: () => Navigator.pop(context),
          ),
        );
      case PostDetailStatus.ready:
        body = BlocListener<CommentsCubit, CommentsState>(
          listenWhen: (a, b) => !b.loading && b.error == null && a.comments.length != b.comments.length,
          listener: (_, cs) => cubit.syncCommentCount(cs.comments.length),
          child: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  controller: _scroll,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      sliver: SliverToBoxAdapter(
                        child: PostCard(post: s.post!, onChanged: cubit.update, onDeleted: cubit.markDeleted, onCommentTap: _toComments),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                      sliver: SliverToBoxAdapter(
                        child: KeyedSubtree(key: _commentsKey, child: OLSectionTitle(tr('Comments'))),
                      ),
                    ),
                    const _InlineComments(),
                  ],
                ),
              ),
              const CommentInputBar(),
            ],
          ),
        );
    }

    return Scaffold(
      appBar: OLTopBar(title: tr('Post'), onBack: () => Navigator.pop(context)),
      body: body,
    );
  }
}

class _InlineComments extends StatelessWidget {
  const _InlineComments();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CommentsCubit>().state;
    if (s.loading) {
      return const SliverToBoxAdapter(child: SizedBox(height: 180, child: OLLoadingList(count: 2, itemHeight: 56)));
    }
    if (s.error != null && s.comments.isEmpty) {
      return SliverToBoxAdapter(
        child: OLErrorView(message: errorText(s.error!), onRetry: context.read<CommentsCubit>().retry),
      );
    }
    if (s.comments.isEmpty) {
      return SliverToBoxAdapter(
        child: OLEmptyState(
          icon: OLIcons.comment,
          title: tr('No comments yet'),
          message: tr('Start the conversation with the first comment.'),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.all(16),
      sliver: SliverList.separated(
        itemCount: s.comments.length,
        separatorBuilder: (_, _) => const SizedBox(height: 20),
        itemBuilder: (_, i) => CommentTile(comment: s.comments[i]),
      ),
    );
  }
}
