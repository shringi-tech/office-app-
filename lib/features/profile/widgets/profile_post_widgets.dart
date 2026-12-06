import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';

TextStyle profileText(BuildContext context, {bool strong = false, bool muted = false, double size = OLType.body}) {
  final c = context.ol;
  return TextStyle(
    fontFamily: OLType.sans,
    fontSize: size,
    fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
    height: 1.5,
    color: muted ? c.muted : c.text,
  );
}

String _likes(int n) => n == 1 ? tr('1 like') : tr('{n} likes', {'n': countFormat(n)});
String _comments(int n) => n == 1 ? tr('1 comment') : tr('{n} comments', {'n': countFormat(n)});

/// Compact post card for the activity lists: time, text, media thumbnail
/// and counts. Opens the post on tap.
class CompactPostCard extends StatelessWidget {
  final Post post;
  final bool showAuthor;
  const CompactPostCard({super.key, required this.post, this.showAuthor = false});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final hasMedia = post.mediaType != MediaType.none && post.mediaUrl.isNotEmpty;
    return Semantics(
      button: true,
      hint: tr('Open post'),
      child: OLCard(
        onTap: () => AppNav.toPost(context, post.id),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    showAuthor && post.authorName.isNotEmpty ? '${post.authorName} · ${timeAgo(post.createdAt)}' : timeAgo(post.createdAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: profileText(context, muted: true),
                  ),
                  if (post.text.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(post.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: profileText(context)),
                  ] else if (hasMedia) ...[
                    const SizedBox(height: 4),
                    Text(post.mediaType == MediaType.video ? tr('Video post') : tr('Photo post'), style: profileText(context)),
                  ],
                  const SizedBox(height: 8),
                  Text('${_likes(post.likeCount)} · ${_comments(post.commentCount)}', style: profileText(context, muted: true)),
                ],
              ),
            ),
            if (hasMedia) ...[
              const SizedBox(width: 12),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(OLGeometry.cardRadius)),
                clipBehavior: Clip.antiAlias,
                child: post.mediaType == MediaType.image
                    ? Image.network(post.mediaUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => const OLHatch(height: 72, label: 'Image'))
                    : ColoredBox(
                        color: c.tint,
                        child: Center(child: Icon(OLIcons.play, color: c.head, semanticLabel: tr('Video'))),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Square tile in the three-column profile grid (PF-07).
class PostGridTile extends StatelessWidget {
  final Post post;
  const PostGridTile({super.key, required this.post});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    Widget content;
    if (post.mediaType == MediaType.image && post.mediaUrl.isNotEmpty) {
      content = Image.network(post.mediaUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => const OLHatch(height: double.infinity, label: 'Post'));
    } else if (post.mediaType == MediaType.video) {
      content = ColoredBox(
        color: c.tint,
        child: Center(child: Icon(OLIcons.play, size: 32, color: c.head)),
      );
    } else {
      content = Container(
        color: c.tint,
        padding: const EdgeInsets.all(8),
        alignment: Alignment.topLeft,
        child: Text(post.text, maxLines: 4, overflow: TextOverflow.ellipsis, style: profileText(context)),
      );
    }
    final label = post.text.isNotEmpty
        ? post.text
        : (post.mediaType == MediaType.video ? tr('Video post') : tr('Photo post'));
    return Semantics(
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: Material(
          color: c.surface,
          child: InkWell(
            onTap: () => AppNav.toPost(context, post.id),
            child: SizedBox.expand(child: content),
          ),
        ),
      ),
    );
  }
}
