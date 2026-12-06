import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/media_view.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';

/// Role as a word (GR-02).
String roleWord(GroupRole r) => switch (r) {
      GroupRole.owner => tr('Owner'),
      GroupRole.admin => tr('Admin'),
      GroupRole.member => tr('Member'),
    };

String memberCountText(int n) => n == 1 ? tr('1 member') : tr('{count} members', {'count': countFormat(n)});

String openWord(bool isOpen) => isOpen ? tr('Open') : tr('Closed');

IconData groupTypeIcon(String type) => type == 'Office/Company' ? OLIcons.office : OLIcons.school;

TextStyle mutedStyle(BuildContext context) =>
    TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.4, color: context.ol.muted);

TextStyle strongStyle(BuildContext context) =>
    TextStyle(fontFamily: OLType.sans, fontSize: 16, fontWeight: FontWeight.w600, height: 1.3, color: context.ol.text);

/// Square icon box used in place of a group picture.
class GroupIconBox extends StatelessWidget {
  final String type;
  const GroupIconBox({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return ExcludeSemantics(
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: c.tint, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
        child: Icon(groupTypeIcon(type), size: 22, color: c.head),
      ),
    );
  }
}

/// One announcement (GR-05).
class AnnouncementCard extends StatelessWidget {
  final Announcement item;
  const AnnouncementCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final when = timeAgo(item.createdAt);
    return OLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OLAvatar.small(name: item.authorName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: strongStyle(context)),
                    Text(when.isEmpty ? item.authorName : '${item.authorName} · $when', style: mutedStyle(context)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(item.content, style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.text)),
          if (item.mediaType != MediaType.none) ...[
            const SizedBox(height: 12),
            OLMediaView(type: item.mediaType, url: item.mediaUrl),
          ],
        ],
      ),
    );
  }
}

/// Poll card: option buttons before voting, percentage bars after (GR-07).
class PollCard extends StatelessWidget {
  final Poll poll;
  final bool busy;
  final ValueChanged<int> onVote;
  const PollCard({super.key, required this.poll, required this.busy, required this.onVote});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final voted = poll.myVote != null;
    return OLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OLTag(tr(poll.categoryLabel)),
              if (poll.anonymous) OLTag(tr('Anonymous'), gold: true),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(poll.question,
                style: TextStyle(
                    fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: OLType.h3, height: 1.3, color: c.text)),
          ),
          if (poll.imageUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            OLMediaView(type: MediaType.image, url: poll.imageUrl, height: 180),
          ],
          const SizedBox(height: 12),
          if (!voted)
            for (var i = 0; i < poll.options.length; i++)
              Padding(
                padding: EdgeInsets.only(bottom: i == poll.options.length - 1 ? 0 : 8),
                child: _OptionButton(label: poll.options[i], onTap: busy ? null : () => onVote(i)),
              )
          else ...[
            for (var i = 0; i < poll.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ResultRow(
                  label: poll.options[i],
                  share: poll.shareFor(i),
                  count: poll.countFor(i),
                  mine: poll.myVote == i,
                ),
              ),
            Text(
              '${tr('You voted {option}', {'option': poll.options[poll.myVote!.clamp(0, poll.options.length - 1)]})} · '
              '${poll.totalVotes == 1 ? tr('1 vote') : tr('{count} votes', {'count': countFormat(poll.totalVotes)})}',
              style: mutedStyle(context),
            ),
          ],
          if (poll.anonymous) ...[
            const SizedBox(height: 8),
            Text(tr('Votes in this poll never show who voted.'), style: mutedStyle(context)),
          ],
        ],
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const _OptionButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Semantics(
      button: true,
      label: tr('Vote {option}', {'option': label}),
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2), side: BorderSide(color: c.strong)),
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: OLGeometry.buttonHeight),
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(label,
                style: TextStyle(
                    fontFamily: OLType.sans,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    height: 1.3,
                    color: onTap == null ? c.muted : c.head)),
          ),
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final String label;
  final double share;
  final int count;
  final bool mine;
  const _ResultRow({required this.label, required this.share, required this.count, required this.mine});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final pct = '${(share * 100).round()}%';
    final votes = count == 1 ? tr('1 vote') : tr('{count} votes', {'count': countFormat(count)});
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (mine) ...[
                Icon(OLIcons.check, size: 20, color: c.head, semanticLabel: tr('Your vote')),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontFamily: OLType.sans,
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: mine ? FontWeight.w600 : FontWeight.w400,
                        color: c.text)),
              ),
              const SizedBox(width: 8),
              Text('$pct  ($votes)', style: TextStyle(fontFamily: OLType.mono, fontSize: 16, color: c.text)),
            ],
          ),
          const SizedBox(height: 4),
          OLBar(value: share),
        ],
      ),
    );
  }
}
