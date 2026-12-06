import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/media_view.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import 'comments_sheet.dart';

/// Public web link for a post (FD-06).
String postLink(String postId) => 'https://office-lafada-app-39827.web.app/post/$postId';

/// Reasons offered when reporting a post (FD-07).
const List<String> kPostReportReasons = [
  'Spam or misleading',
  'Harassment or bullying',
  'Hate speech',
  'Nudity or sexual content',
  'Violence or threats',
  'Something else',
];

/// A feed post card (FD-01 to FD-08). Reused by the feed, profile and detail
/// screens. Changes such as likes and comment counts are reported through
/// [onChanged]; [onDeleted] is called after the author deletes the post.
class PostCard extends StatefulWidget {
  final Post post;
  final ValueChanged<Post> onChanged;
  final VoidCallback? onDeleted;

  /// Called instead of opening the comments sheet, for screens that already
  /// show the comments inline.
  final VoidCallback? onCommentTap;

  const PostCard({super.key, required this.post, required this.onChanged, this.onDeleted, this.onCommentTap});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _liking = false;
  bool _busy = false;

  Post get post => widget.post;

  String get _roleLabel => switch (post.authorRole) {
    'student' => tr('Student'),
    'employee' => tr('Employee'),
    '' => '',
    final r => tr(r),
  };

  Future<void> _toggleLike() async {
    if (_liking) return;
    final before = post;
    final liked = !before.likedByMe;
    final after = before.copyWith(likedByMe: liked, likeCount: (before.likeCount + (liked ? 1 : -1)).clamp(0, 1 << 31).toInt());
    final repo = context.repos.feed;
    setState(() => _liking = true);
    widget.onChanged(after);
    try {
      await repo.setLike(before.id, liked);
    } catch (e) {
      if (!mounted) return;
      widget.onChanged(before);
      showOLSnack(context, errorText(e));
    } finally {
      if (mounted) setState(() => _liking = false);
    }
  }

  Future<void> _openComments() async {
    if (widget.onCommentTap != null) {
      widget.onCommentTap!();
      return;
    }
    final count = await showCommentsSheet(context, post);
    if (!mounted || count == null || count == widget.post.commentCount) return;
    widget.onChanged(widget.post.copyWith(commentCount: count));
  }

  Future<void> _share() async {
    final link = postLink(post.id);
    final snippet = post.text.trim();
    final text = snippet.isEmpty
        ? tr('See this post by {name} on Office Lafada: {link}', {'name': post.authorName, 'link': link})
        : tr('{name} on Office Lafada: "{text}" {link}', {
            'name': post.authorName,
            'text': snippet.length > 140 ? '${snippet.substring(0, 140)}...' : snippet,
            'link': link,
          });
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: tr('Post on Office Lafada')));
    } catch (_) {
      if (mounted) showOLSnack(context, tr('Could not open sharing on this device.'));
    }
  }

  Future<void> _delete() async {
    final ok = await confirmOL(
      context,
      title: tr('Delete post?'),
      message: tr('This post, its photo or video, likes and comments will be removed permanently.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    final repo = context.repos.feed;
    setState(() => _busy = true);
    try {
      await repo.deletePost(post);
      if (!mounted) return;
      showOLSnack(context, tr('Post deleted'));
      widget.onDeleted?.call();
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (_) => const _ReportSheet(),
    );
    if (reason == null || !mounted) return;
    final repo = context.repos.feed;
    setState(() => _busy = true);
    try {
      await repo.report(post.id, reason);
      if (mounted) showOLSnack(context, tr('Thank you. We will review this post.'));
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final mine = post.authorId.isNotEmpty && post.authorId == context.uid;
    final meta = [_roleLabel, post.authorOrg, timeAgo(post.createdAt)].where((s) => s.isNotEmpty).join(' · ');
    void openAuthor() => AppNav.toUser(context, post.authorId);

    return OLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                button: true,
                label: tr('Open profile of {name}', {'name': post.authorName}),
                excludeSemantics: true,
                child: InkWell(
                  onTap: openAuthor,
                  child: OLAvatar(name: post.authorName, url: post.authorAvatar),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: openAuthor,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text),
                      ),
                      if (meta.isNotEmpty)
                        Text(
                          meta,
                          style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.4, color: c.muted),
                        ),
                    ],
                  ),
                ),
              ),
              _busy
                  ? const SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                    )
                  : PopupMenuButton<String>(
                      icon: Icon(OLIcons.more, color: c.text),
                      tooltip: tr('Post options'),
                      onSelected: (v) => v == 'delete' ? _delete() : _report(),
                      itemBuilder: (_) => [
                        if (mine)
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(OLIcons.delete, color: c.danger),
                                const SizedBox(width: 12),
                                Text(tr('Delete post'), style: TextStyle(color: c.danger)),
                              ],
                            ),
                          ),
                        if (!mine)
                          PopupMenuItem(
                            value: 'report',
                            child: Row(
                              children: [
                                Icon(OLIcons.flag, color: c.text),
                                const SizedBox(width: 12),
                                Text(tr('Report post')),
                              ],
                            ),
                          ),
                      ],
                    ),
            ],
          ),
          if (post.text.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              post.text,
              style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.text),
            ),
          ],
          if (post.mediaType != MediaType.none) ...[const SizedBox(height: 12), OLMediaView(type: post.mediaType, url: post.mediaUrl)],
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-8, 4),
            child: Wrap(
              spacing: 4,
              children: [
                OLActionLink(
                  icon: post.likedByMe ? OLIcons.liked : OLIcons.like,
                  label: countFormat(post.likeCount),
                  active: post.likedByMe,
                  onTap: _toggleLike,
                  semanticLabel: post.likedByMe
                      ? tr('Unlike. {n} likes', {'n': countFormat(post.likeCount)})
                      : tr('Like. {n} likes', {'n': countFormat(post.likeCount)}),
                ),
                OLActionLink(
                  icon: OLIcons.comment,
                  label: countFormat(post.commentCount),
                  onTap: _openComments,
                  semanticLabel: tr('Comments. {n} comments', {'n': countFormat(post.commentCount)}),
                ),
                OLActionLink(icon: OLIcons.share, label: tr('Share'), onTap: _share),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String? _reason;

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.strong, width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: OLHeading(tr('Report post'), size: OLType.h3)),
                  IconButton(icon: const Icon(OLIcons.close), tooltip: tr('Close'), onPressed: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                tr('Why are you reporting this post? You can report a post only once.'),
                style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted),
              ),
              const SizedBox(height: 12),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (v) => setState(() => _reason = v),
                child: Column(
                  children: [
                    for (final r in kPostReportReasons)
                      RadioListTile<String>(
                        value: r,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          tr(r),
                          style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.text),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OLButton(tr('Submit report'), icon: OLIcons.flag, onPressed: _reason == null ? null : () => Navigator.pop(context, _reason)),
            ],
          ),
        ),
      ),
    );
  }
}
