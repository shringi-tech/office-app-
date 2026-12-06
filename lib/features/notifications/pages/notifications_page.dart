import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/notification_nav.dart';
import '../../../app/repos.dart';
import '../../../app/session/badges_cubit.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/notifications_cubit.dart';

/// Line icon for a notification type.
IconData notificationIcon(String type) => switch (type) {
  'like' => OLIcons.like,
  'comment' => OLIcons.comment,
  'group_invite' => OLIcons.groups,
  'join_request' => OLIcons.addPerson,
  'announcement' => OLIcons.megaphone,
  'poll' => OLIcons.poll,
  'message' => OLIcons.chats,
  'friend_request' || 'friend_accept' => OLIcons.addPerson,
  'call' => OLIcons.phone,
  'missed_call' => OLIcons.endCall,
  _ => OLIcons.bell,
};

/// Notification centre (DB-04, NT-04). Reads the shared list from
/// [BadgesCubit]; tapping an item marks it read and opens its target.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (ctx) => NotificationsCubit(ctx.repos.notifications, ctx.uid), child: const _NotificationsView());
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView();

  Future<void> _open(BuildContext context, AppNotification n) async {
    final cubit = context.read<NotificationsCubit>();
    // Opening does not wait for the read flag to be saved.
    cubit.markRead(n).catchError((Object e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    });
    await openNotification(context, n);
  }

  Future<void> _markAll(BuildContext context, List<AppNotification> list) async {
    try {
      await context.read<NotificationsCubit>().markAllRead(list);
      if (context.mounted) showOLSnack(context, tr('All notifications marked as read'));
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  Future<void> _delete(BuildContext context, AppNotification n) async {
    try {
      await context.read<NotificationsCubit>().delete(n);
      if (context.mounted) showOLSnack(context, tr('Notification deleted'));
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  Future<void> _markOne(BuildContext context, AppNotification n) async {
    try {
      await context.read<NotificationsCubit>().markRead(n);
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = context.watch<BadgesCubit>().state.notificationList;
    final actions = context.watch<NotificationsCubit>().state;
    final list = actions.apply(source);
    final hasUnread = list.any((n) => !n.read);

    return Scaffold(
      appBar: OLTopBar(
        title: tr('Notifications'),
        onBack: () => Navigator.pop(context),
        actions: [
          OLButton.quiet(
            tr('Mark all read'),
            loading: actions.markingAll,
            onPressed: hasUnread && !actions.markingAll ? () => _markAll(context, list) : null,
          ),
        ],
      ),
      body: list.isEmpty
          ? SingleChildScrollView(
              child: OLEmptyState(
                icon: OLIcons.bell,
                title: tr('No notifications'),
                message: tr('Likes, comments, group updates, messages and requests will appear here.'),
                actionLabel: tr('Back to Home'),
                onAction: () => Navigator.pop(context),
              ),
            )
          : ListView.builder(
              itemCount: list.length,
              itemBuilder: (_, i) {
                final n = list[i];
                return Dismissible(
                  key: ValueKey('n-${n.id}'),
                  direction: DismissDirection.endToStart,
                  background: _DeleteBackground(),
                  onDismissed: (_) => _delete(context, n),
                  child: _NotificationRow(
                    n: n,
                    onTap: () => _open(context, n),
                    onDelete: () => _delete(context, n),
                    onMarkRead: n.read ? null : () => _markOne(context, n),
                  ),
                );
              },
            ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Container(
      color: c.danger,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(OLIcons.delete, color: c.surface),
          const SizedBox(width: 8),
          Text(
            tr('Delete'),
            style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.surface),
          ),
        ],
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  final AppNotification n;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onMarkRead;
  const _NotificationRow({required this.n, required this.onTap, required this.onDelete, this.onMarkRead});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final unread = !n.read;
    return Semantics(
      button: true,
      label: unread ? tr('New notification') : null,
      child: Material(
        color: unread ? c.tint : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c.tint,
                    border: Border.all(color: c.line),
                    borderRadius: BorderRadius.circular(OLGeometry.cardRadius),
                  ),
                  child: Icon(notificationIcon(n.type), color: c.head, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.title,
                        style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text),
                      ),
                      if (n.body.isNotEmpty)
                        Text(
                          n.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.4, color: c.muted),
                        ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (unread) OLTag(tr('New'), gold: true),
                          if (n.createdAt != null)
                            Text(
                              timeAgo(n.createdAt),
                              style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(OLIcons.more, color: c.text),
                  tooltip: tr('Notification options'),
                  onSelected: (v) => v == 'read' ? onMarkRead?.call() : onDelete(),
                  itemBuilder: (_) => [
                    if (onMarkRead != null)
                      PopupMenuItem(
                        value: 'read',
                        child: Row(
                          children: [
                            Icon(OLIcons.check, color: c.text),
                            const SizedBox(width: 12),
                            Text(tr('Mark as read')),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(OLIcons.delete, color: c.danger),
                          const SizedBox(width: 12),
                          Text(tr('Delete'), style: TextStyle(color: c.danger)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
