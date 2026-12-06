import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/badges_cubit.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/chats_cubit.dart';

/// Chats tab body (MS-04, MS-08): inner tabs for chats and friend requests.
/// Shown under the shell's top bar, so it has no AppBar of its own.
class ChatsTab extends StatelessWidget {
  const ChatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) {
        final badges = ctx.read<BadgesCubit>().state;
        final cubit = ChatsCubit(profiles: ctx.repos.profiles, social: ctx.repos.social);
        cubit.ensure(ChatsCubit.neededUids(ctx.uid, badges.chatList, badges.requestList));
        return cubit;
      },
      child: const _ChatsBody(),
    );
  }
}

class _ChatsBody extends StatelessWidget {
  const _ChatsBody();

  @override
  Widget build(BuildContext context) {
    final requests = context.select<BadgesCubit, int>((b) => b.state.requestList.length);
    return BlocListener<BadgesCubit, BadgesState>(
      listenWhen: (a, b) => a.chatList != b.chatList || a.requestList != b.requestList,
      listener: (ctx, s) => ctx.read<ChatsCubit>().ensure(ChatsCubit.neededUids(ctx.uid, s.chatList, s.requestList)),
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          body: Column(
            children: [
              TabBar(
                tabs: [
                  Tab(height: 48, text: tr('Chats')),
                  Tab(
                    height: 48,
                    child: Semantics(
                      label: requests > 0 ? tr('Requests, {n} pending', {'n': '$requests'}) : tr('Requests'),
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: Text(tr('Requests'), overflow: TextOverflow.ellipsis)),
                          if (requests > 0) ...[const SizedBox(width: 8), OLBadge(count: requests)],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const Expanded(
                child: TabBarView(children: [_ChatList(), _RequestList()]),
              ),
            ],
          ),
          floatingActionButton: OLFab(
            label: tr('Find people'),
            icon: OLIcons.addPerson,
            heroTag: 'chats-find-people',
            onPressed: () => AppNav.toSearch(context),
          ),
        ),
      ),
    );
  }
}

class _ChatList extends StatelessWidget {
  const _ChatList();

  @override
  Widget build(BuildContext context) {
    final badges = context.watch<BadgesCubit>().state;
    final chats = badges.chatList;
    final me = context.uid;
    final st = context.watch<ChatsCubit>().state;

    if (!badges.chatsLoaded) return const OLLoadingList(itemHeight: 64);
    if (chats.isEmpty) {
      return OLEmptyState(
        icon: OLIcons.chats,
        title: tr('No chats yet'),
        message: tr('A chat opens when a friend request is accepted. Find people you know to get started.'),
        actionLabel: tr('Find people'),
        onAction: () => AppNav.toSearch(context),
      );
    }
    final others = chats.map((c) => c.otherOf(me)).toList();
    final anyKnown = others.any(st.profiles.containsKey);
    if (!anyKnown && st.loading) return const OLLoadingList(itemHeight: 64);
    if (!anyKnown && st.error != null) {
      return OLErrorView(
        message: st.error!,
        onRetry: () => context.read<ChatsCubit>().ensure(others),
      );
    }
    return RefreshIndicator(
      onRefresh: () => context.read<ChatsCubit>().ensure(others, force: true),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: chats.length,
        itemBuilder: (_, i) => _ChatRow(chat: chats[i], me: me, profile: st.profiles[others[i]]),
      ),
    );
  }
}

/// Short time for the chat list: clock time today, "Yesterday", the weekday
/// within a week, then the date.
String _listTime(DateTime? t) {
  if (t == null) return '';
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  if (diff <= 0) return clockTime(t);
  if (diff == 1) return tr('Yesterday');
  if (diff < 7) return DateFormat('EEE').format(t);
  return shortDate(t);
}

class _ChatRow extends StatelessWidget {
  final Chat chat;
  final String me;
  final PublicProfile? profile;
  const _ChatRow({required this.chat, required this.me, required this.profile});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final other = chat.otherOf(me);
    final name = profile?.name ?? tr('Office Lafada member');
    final unread = chat.unreadFor(me);
    final online = isOnline(profile?.lastSeen);
    final preview = chat.lastMessage.isEmpty
        ? tr('Say hello')
        : (chat.lastSenderId == me ? tr('You: {text}', {'text': chat.lastMessage}) : chat.lastMessage);
    final time = _listTime(chat.lastMessageAt);
    final semantic = [
      name,
      if (online) tr('online'),
      preview,
      if (time.isNotEmpty) time,
      if (unread > 0) tr('{n} unread', {'n': '$unread'}),
    ].join(', ');

    return Semantics(
      button: true,
      label: semantic,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => AppNav.toChat(context, chat.id, other),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(
            children: [
              OLAvatar(name: name, url: profile?.profilePicUrl, online: online),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w600, color: c.text, fontSize: OLType.body)),
                        ),
                        const SizedBox(width: 12),
                        Text(time, style: TextStyle(color: c.muted, fontSize: OLType.body)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(preview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: unread > 0 ? c.text : c.muted,
                                fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.w400,
                                fontSize: OLType.body,
                              )),
                        ),
                        if (unread > 0) ...[const SizedBox(width: 12), OLBadge(count: unread)],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList();

  @override
  Widget build(BuildContext context) {
    final requests = context.watch<BadgesCubit>().state.requestList;
    final st = context.watch<ChatsCubit>().state;
    if (requests.isEmpty) {
      return OLEmptyState(
        icon: OLIcons.addPerson,
        title: tr('No requests'),
        message: tr('Friend requests you receive will appear here.'),
        actionLabel: tr('Find people'),
        onAction: () => AppNav.toSearch(context),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: requests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (_, i) {
        final r = requests[i];
        return _RequestCard(request: r, profile: st.profiles[r.from], busy: st.busyRequests.contains(r.id));
      },
    );
  }
}

class _RequestCard extends StatefulWidget {
  final FriendRequest request;
  final PublicProfile? profile;
  final bool busy;
  const _RequestCard({required this.request, required this.profile, required this.busy});

  @override
  State<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends State<_RequestCard> {
  bool? _accepting;

  Future<void> _respond(bool accept) async {
    setState(() => _accepting = accept);
    final name = widget.profile?.name ?? widget.request.fromName;
    try {
      await context.read<ChatsCubit>().respond(widget.request.id, accept);
      if (!mounted) return;
      showOLSnack(
          context, accept ? tr('You and {name} are now friends', {'name': name}) : tr('Request declined'));
    } catch (e) {
      if (!mounted) return;
      showOLSnack(context, errorText(e));
    } finally {
      if (mounted) setState(() => _accepting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final r = widget.request;
    final p = widget.profile;
    final name = p?.name.isNotEmpty == true ? p!.name : r.fromName;
    final detail = p == null
        ? ''
        : [tr(p.roleLabel), if (p.organization.isNotEmpty) p.organization].join(' · ');
    final busy = widget.busy;
    return OLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => AppNav.toUser(context, r.from),
            child: Row(
              children: [
                OLAvatar(name: name, url: p?.profilePicUrl.isNotEmpty == true ? p!.profilePicUrl : r.fromAvatar),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: TextStyle(fontWeight: FontWeight.w600, color: c.text, fontSize: OLType.body)),
                      if (detail.isNotEmpty) Text(detail, style: TextStyle(color: c.muted, fontSize: OLType.body)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OLButton.outline(
                  tr('Decline'),
                  loading: busy && _accepting == false,
                  onPressed: busy ? null : () => _respond(false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OLButton(
                  tr('Accept'),
                  loading: busy && _accepting == true,
                  onPressed: busy ? null : () => _respond(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
