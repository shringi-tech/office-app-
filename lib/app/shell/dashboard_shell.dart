import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ol_widgets.dart';
import '../../features/chats/pages/chats_tab.dart';
import '../../features/confessions/pages/confessions_tab.dart';
import '../../features/groups/pages/groups_tab.dart';
import '../../features/home/pages/feed_tab.dart';
import '../../features/mail/pages/mail_tab.dart';
import '../router.dart';
import '../session/badges_cubit.dart';
import '../session/session_cubit.dart';

/// Five-tab shell: Home, Groups, Mail, Confess, Chats (PRD D.2).
class DashboardShell extends StatefulWidget {
  final int initialTab;
  const DashboardShell({super.key, this.initialTab = 0});

  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell> {
  late int _tab = widget.initialTab.clamp(0, 4);
  int _walkStep = 0;
  bool _walkDismissed = false;

  static const _titles = ['Home', 'Groups', 'Smart Mail', 'Confession Zone', 'Chats'];
  static const _labels = ['Home', 'Groups', 'Mail', 'Confess', 'Chats'];
  static const _icons = [OLIcons.home, OLIcons.groups, OLIcons.mail, OLIcons.confess, OLIcons.chats];

  // Built lazily and kept alive so each tab keeps its scroll and state.
  final List<Widget?> _pages = List.filled(5, null);

  Widget _page(int i) => _pages[i] ??= switch (i) {
        0 => const FeedTab(),
        1 => const GroupsTab(),
        2 => const MailTab(),
        3 => const ConfessionsTab(),
        _ => const ChatsTab(),
      };

  static const _walkthrough = [
    ('Home feed', 'Share posts, photos and videos with your network. Like, comment and report from each card.'),
    ('Groups', 'Join your college, school or office group. Read announcements, vote in polls and invite people with their consent.'),
    ('Smart Mail', 'Write a rough thought or paste a draft and get five ready-to-send emails in different tones.'),
    ('Confession Zone', 'Post anonymously. Your identity stays on the server and is never shown to anyone.'),
    ('Chats and calls', 'Chat one to one with friends, send photos and start voice or video calls.'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final session = context.watch<SessionCubit>().state;
    final badges = context.watch<BadgesCubit>().state;
    final profile = session.profile;
    final showWalk = !_walkDismissed && session.user != null && !session.user!.hasSeenWalkthrough;

    final scaffold = Scaffold(
      appBar: OLTopBar(
        title: tr(_titles[_tab]),
        actions: [
          OLIconBadgeButton(
            icon: OLIcons.bell,
            label: tr('Notifications'),
            count: badges.notifications,
            onPressed: () => AppNav.toNotifications(context),
          ),
          Semantics(
            button: true,
            label: tr('My profile'),
            child: InkWell(
              onTap: () => AppNav.toMyProfile(context),
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: OLGeometry.touch,
                height: OLGeometry.touch,
                child: Center(child: OLAvatar.small(name: profile?.name ?? '', url: profile?.profilePicUrl)),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: [for (var i = 0; i < 5; i++) i == _tab || _pages[i] != null ? _page(i) : const SizedBox()]),
      bottomNavigationBar: _TabBar(
        index: _tab,
        labels: _labels.map(tr).toList(),
        icons: _icons,
        badges: [0, 0, 0, 0, badges.chats + badges.requests],
        onTap: showWalk ? null : (i) => setState(() => _tab = i),
      ),
    );

    if (!showWalk) return scaffold;

    final step = _walkthrough[_walkStep];
    return Stack(
      children: [
        scaffold,
        Positioned.fill(child: ColoredBox(color: c.scrim)),
        Positioned(
          left: 16,
          right: 16,
          bottom: OLGeometry.tabBar + 16 + MediaQuery.of(context).padding.bottom,
          child: Material(
            color: c.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4), side: BorderSide(color: c.line)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      OLTag(tr('Step {n} of 5', {'n': '${_walkStep + 1}'}), gold: true),
                      const Spacer(),
                      OLButton.quiet(tr('Skip'), onPressed: _finishWalk),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OLHeading(tr(step.$1), size: OLType.title),
                  const SizedBox(height: 8),
                  Text(tr(step.$2), style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.body, height: 1.5)),
                  const SizedBox(height: 16),
                  OLButton(
                    _walkStep == 4 ? tr('Get started') : tr('Next'),
                    onPressed: () {
                      if (_walkStep == 4) {
                        _finishWalk();
                      } else {
                        setState(() {
                          _walkStep++;
                          _tab = _walkStep;
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _finishWalk() {
    setState(() {
      _walkDismissed = true;
      _tab = 0;
    });
    context.read<SessionCubit>().markWalkthroughSeen();
  }
}

class _TabBar extends StatelessWidget {
  final int index;
  final List<String> labels;
  final List<IconData> icons;
  final List<int> badges;
  final ValueChanged<int>? onTap;
  const _TabBar({required this.index, required this.labels, required this.icons, required this.badges, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return SafeArea(
      top: false,
      child: Container(
        height: OLGeometry.tabBar,
        decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.line))),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == index,
                  button: true,
                  label: badges[i] > 0 ? '${labels[i]}, ${badges[i]} ${tr('unread')}' : labels[i],
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: onTap == null ? null : () => onTap!(i),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: i == index ? c.strong : Colors.transparent, width: 3)),
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(icons[i], size: 24, color: i == index ? c.head : c.muted),
                              const SizedBox(height: 2),
                              Text(labels[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.fade,
                                  softWrap: false,
                                  style: TextStyle(
                                      fontFamily: OLType.sans,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16,
                                      height: 1.1,
                                      color: i == index ? c.head : c.muted)),
                            ],
                          ),
                          if (badges[i] > 0) Positioned(top: 4, right: 8, child: OLBadge(count: badges[i])),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
