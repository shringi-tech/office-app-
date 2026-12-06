import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/services/localization_service.dart';

// Tab screens
import '../../../home/presentation/pages/feed_page.dart';
import '../../../groups/presentation/pages/groups_page.dart';
import '../../../smart_mail/presentation/pages/smart_mail_page.dart';
import '../../../confessions/presentation/pages/confessions_page.dart';
import '../../../messages/presentation/pages/messages_page.dart';
import '../../../notifications/presentation/pages/notification_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _currentIndex = 0;
  bool _showWalkthrough = false;
  int _walkthroughStep = 0;

  final List<Widget> _pages = [
    const FeedPage(),
    const GroupsPage(),
    const SmartMailPage(),
    const ConfessionsPage(),
    const MessagesPage(),
  ];

  final List<String> _titles = [
    'Office Lafada',
    'Groups Network',
    'Smart Mail AI',
    'Confession Zone',
    'Chats & Calls',
  ];

  @override
  void initState() {
    super.initState();
    // Bypassed dashboard tutorial walkthrough overlay
  }

  Future<void> _checkWalkthrough() async {
    final user = FirebaseService.instance.currentUser;
    if (user == null) return;

    final prefs = await SharedPreferences.getInstance();
    final key = 'walkthrough_shown_${user.uid}';
    final hasShownLocal = prefs.getBool(key) ?? false;

    if (!hasShownLocal && !user.hasSeenWalkthrough) {
      setState(() {
        _showWalkthrough = true;
        _walkthroughStep = 0;
        _currentIndex = 0;
      });
    }
  }

  Future<void> _dismissWalkthrough() async {
    final user = FirebaseService.instance.currentUser;
    if (user != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('walkthrough_shown_${user.uid}', true);
      await FirebaseService.instance.completeWalkthrough(user.uid);
    }
    setState(() {
      _showWalkthrough = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = FirebaseService.instance.currentUser;
    final loc = LocalizationService.instance;

    final dashboardContent = Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          loc.translate(_titles[_currentIndex]),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        actions: [
          // Push notification bell
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded, size: 28),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NotificationPage()),
                  );
                },
              ),
              // Unread notification badge
              StreamBuilder<List<AppNotification>>(
                stream: FirebaseService.instance.getNotificationsStream(),
                builder: (context, snapshot) {
                  if (snapshot.hasData) {
                    final unreadCount = snapshot.data!.where((n) => !n.isRead).length;
                    if (unreadCount > 0) {
                      return Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: AppTheme.errorRed,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            '$unreadCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                  }
                  return const SizedBox();
                },
              ),
            ],
          ),
          
          // User avatar
          GestureDetector(
            onTap: () {
              Navigator.pushNamed(context, AppRoutes.editProfile);
            },
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0, left: 8.0),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: AppTheme.primarySkyBlue.withOpacity(0.2),
                backgroundImage: NetworkImage(
                  user?.profilePicUrl ?? 'https://api.dicebear.com/7.x/bottts/png?seed=Demo',
                ),
              ),
            ),
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _pages[_currentIndex],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _showWalkthrough ? null : (idx) {
          setState(() {
            _currentIndex = idx;
          });
        },
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home_outlined),
            activeIcon: const Icon(Icons.home_rounded),
            label: loc.translate('Home'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.business_outlined),
            activeIcon: const Icon(Icons.business_rounded),
            label: loc.translate('Groups'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.mark_email_read_outlined),
            activeIcon: const Icon(Icons.mark_email_read_rounded),
            label: loc.translate('Smart Mail'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.theater_comedy_outlined),
            activeIcon: const Icon(Icons.theater_comedy_rounded),
            label: loc.translate('Confessions'),
          ),
          BottomNavigationBarItem(
            icon: StreamBuilder<List<Chat>>(
              stream: FirebaseService.instance.getChatsStream(),
              builder: (context, snapshot) {
                final unreadCount = snapshot.hasData
                    ? snapshot.data!.fold<int>(0, (sum, chat) => sum + chat.unreadCount)
                    : 0;
                if (unreadCount > 0) {
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.forum_outlined),
                      Positioned(
                        right: -6,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: AppTheme.errorRed,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            '$unreadCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return const Icon(Icons.forum_outlined);
              },
            ),
            activeIcon: StreamBuilder<List<Chat>>(
              stream: FirebaseService.instance.getChatsStream(),
              builder: (context, snapshot) {
                final unreadCount = snapshot.hasData
                    ? snapshot.data!.fold<int>(0, (sum, chat) => sum + chat.unreadCount)
                    : 0;
                if (unreadCount > 0) {
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.forum_rounded),
                      Positioned(
                        right: -6,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: AppTheme.errorRed,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            '$unreadCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return const Icon(Icons.forum_rounded);
              },
            ),
            label: loc.translate('Messages'),
          ),
        ],
      ),
    );

    if (!_showWalkthrough) {
      return dashboardContent;
    }

    // Wrap Dashboard in Stack with Walkthrough Overlay
    return Stack(
      children: [
        dashboardContent,
        Positioned.fill(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 1.5, sigmaY: 1.5),
            child: Container(
              color: Colors.black.withOpacity(0.35),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SingleChildScrollView(
                  child: Container(
                    margin: const EdgeInsets.only(left: 20, right: 20, bottom: 96),
                    constraints: const BoxConstraints(maxWidth: 420),
                    decoration: BoxDecoration(
                      color: theme.brightness == Brightness.dark ? const Color(0xFF1E1E1E) : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: theme.brightness == Brightness.dark ? Colors.white10 : Colors.grey[200]!,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.25),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        )
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Top Header row with Step count and Skip
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.primarySkyBlue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'STEP ${_walkthroughStep + 1} OF 5',
                                  style: const TextStyle(
                                    color: AppTheme.primarySkyBlue,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 10,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _dismissWalkthrough,
                                child: Text(
                                  loc.translate('Skip'),
                                  style: TextStyle(
                                    color: theme.brightness == Brightness.dark ? Colors.white60 : AppTheme.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Dynamic Step Content
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: _buildWalkthroughStepContent(theme, loc),
                          ),
                          const SizedBox(height: 24),

                          // Bottom Indicators & Control Buttons
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Dot Indicators
                              Row(
                                children: List.generate(5, (idx) {
                                  final isActive = idx == _walkthroughStep;
                                  return AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    margin: const EdgeInsets.only(right: 6),
                                    width: isActive ? 18 : 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isActive ? AppTheme.primarySkyBlue : (theme.brightness == Brightness.dark ? Colors.white24 : Colors.grey[300]),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  );
                                }),
                              ),

                              // Next / Get Started Buttons
                              ElevatedButton(
                                onPressed: () {
                                  if (_walkthroughStep < 4) {
                                    setState(() {
                                      _walkthroughStep++;
                                      _currentIndex = _walkthroughStep; // Sync!
                                    });
                                  } else {
                                    _dismissWalkthrough();
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  backgroundColor: AppTheme.primarySkyBlue,
                                  foregroundColor: Colors.white,
                                ),
                                child: Text(
                                  _walkthroughStep == 4 
                                      ? loc.translate('Get Started! 🚀')
                                      : loc.translate('Next'),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWalkthroughStepContent(ThemeData theme, LocalizationService loc) {
    switch (_walkthroughStep) {
      case 0:
        return Column(
          key: const ValueKey(0),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.primarySkyBlue.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.home_rounded, size: 48, color: AppTheme.primarySkyBlue),
            ),
            const SizedBox(height: 16),
            Text(
              loc.translate('Office Feed 📱'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('This is your central feed. Browse posts, share photos/videos, like, and comment on updates from your workplace or college network.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        );
      case 1:
        return Column(
          key: const ValueKey(1),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.secondaryLightGreen.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.business_rounded, size: 48, color: AppTheme.secondaryLightGreen),
            ),
            const SizedBox(height: 16),
            Text(
              loc.translate('Groups Network 🏢'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('Collaborate in group channels. Post announcements, start polls, and invite peers under the same organization domain.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        );
      case 2:
        return Column(
          key: const ValueKey(2),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.primarySkyBlue.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.mark_email_read_rounded, size: 48, color: AppTheme.primarySkyBlue),
            ),
            const SizedBox(height: 16),
            Text(
              loc.translate('Smart Mail AI 🔮'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('Draft polished, professional emails with AI. Refine raw texts into standard, brief, or detailed emails with selected corporate tones.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        );
      case 3:
        return Column(
          key: const ValueKey(3),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.theater_comedy_rounded, size: 48, color: Colors.orange),
            ),
            const SizedBox(height: 16),
            Text(
              loc.translate('Confession Zone 🎭'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('Express yourself anonymously with 100% privacy. Share secrets and react with emojis. Safe and moderated content environment.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        );
      case 4:
      default:
        return Column(
          key: const ValueKey(4),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.purple.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.forum_rounded, size: 48, color: Colors.purple),
            ),
            const SizedBox(height: 16),
            Text(
              loc.translate('Chats & Calls 💬'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('Chat in real-time with colleagues, send media, and initiate instant high-definition voice or video calls powered by Agora.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        );
    }
  }
}
