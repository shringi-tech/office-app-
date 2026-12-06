import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/widgets/shimmer_loader.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/services/localization_service.dart';
import '../bloc/message_bloc.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _addFriendController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    context.read<MessageBloc>().add(MessageLoadChatsRequested());
    context.read<MessageBloc>().add(MessageRequestsLoadRequested());
  }

  @override
  void dispose() {
    _tabController.dispose();
    _addFriendController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: BlocConsumer<MessageBloc, MessageState>(
        listener: (context, state) {
          if (state is MessageActionSuccess) {
            final type = state.actionType;
            if (type == 'add_friend') {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Friend request sent! 🤝'),
                  backgroundColor: AppTheme.secondaryLightGreen,
                ),
              );
            } else if (type == 'respond') {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Connection request updated.'),
                  backgroundColor: AppTheme.secondaryLightGreen,
                ),
              );
              // Force reload
              context.read<MessageBloc>().add(MessageLoadChatsRequested());
            }
          } else if (state is MessageError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message), backgroundColor: AppTheme.errorRed),
            );
          }
        },
        builder: (context, state) {
          final loc = LocalizationService.instance;
          final isDark = theme.brightness == Brightness.dark;
          return Column(
            children: [
                TabBar(
                  controller: _tabController,
                  labelColor: AppTheme.primarySkyBlue,
                  unselectedLabelColor: isDark ? Colors.white60 : AppTheme.textSecondary,
                  indicatorColor: AppTheme.primarySkyBlue,
                  tabs: [
                    Tab(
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
                                const Icon(Icons.chat_rounded),
                                Positioned(
                                  right: -8,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: const BoxDecoration(
                                      color: AppTheme.errorRed,
                                      shape: BoxShape.circle,
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 14,
                                      minHeight: 14,
                                    ),
                                    child: Text(
                                      '$unreadCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }
                          return const Icon(Icons.chat_rounded);
                        },
                      ),
                      text: loc.translate('Chats'),
                    ),
                    Tab(icon: const Icon(Icons.people_outline_rounded), text: loc.translate('Friends')),
                    Tab(
                      icon: StreamBuilder<List<FriendRequest>>(
                        stream: FirebaseService.instance.getFriendRequestsStream(),
                        builder: (context, snapshot) {
                          final pendingCount = snapshot.hasData ? snapshot.data!.length : 0;
                          if (pendingCount > 0) {
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                const Icon(Icons.people_alt_rounded),
                                Positioned(
                                  right: -8,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: const BoxDecoration(
                                      color: AppTheme.errorRed,
                                      shape: BoxShape.circle,
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 14,
                                      minHeight: 14,
                                    ),
                                    child: Text(
                                      '$pendingCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }
                          return const Icon(Icons.people_alt_rounded);
                        },
                      ),
                      text: loc.translate('Requests'),
                    ),
                  ],
                ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: Chats Stream List
                    _buildChatsTab(theme),

                    // Tab 2: Friends List
                    _buildFriendsTab(theme),

                    // Tab 3: Pending Friend Requests
                    _buildRequestsTab(theme),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.primarySkyBlue,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: () {
          Navigator.pushNamed(context, AppRoutes.searchUsers);
        },
        child: const Icon(Icons.search_rounded, size: 28),
      ),
    );
  }

  Widget _buildChatsTab(ThemeData theme) {
    final currentUser = FirebaseService.instance.currentUser;
    final loc = LocalizationService.instance;

    return StreamBuilder<List<Chat>>(
      stream: FirebaseService.instance.getChatsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ShimmerLoader.listSkeleton();
        }

        final chats = snapshot.data ?? [];
        if (chats.isEmpty) {
          return EmptyState(
            icon: Icons.forum_rounded,
            title: 'No Direct Messages',
            description: 'Start connecting with friends to chat, make voice, or video calls!',
            actionLabel: 'Connect Friends',
            onAction: () {
              Navigator.pushNamed(context, AppRoutes.searchUsers);
            },
          );
        }

        return ListView.builder(
          itemCount: chats.length,
          itemBuilder: (context, idx) {
            final chat = chats[idx];
            final parts = chat.id.split('_');
            final otherId = parts.first == currentUser?.uid ? parts.last : parts.first;

            return FutureBuilder<UserProfile?>(
              future: FirebaseService.instance.getOtherUserProfile(otherId),
              builder: (context, friendSnap) {
                final friend = friendSnap.data;
                final name = friend?.name ?? 'Loading...';
                final avatar = friend?.profilePicUrl ?? 'https://api.dicebear.com/7.x/bottts/png?seed=Friend';
                final online = friend?.isOnline ?? false;

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
                  child: ListTile(
                    leading: Stack(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundImage: NetworkImage(avatar),
                        ),
                        if (online)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: AppTheme.secondaryLightGreen,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                            ),
                          ),
                      ],
                    ),
                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      chat.lastMessage.contains("friends! Say hello")
                          ? loc.translate("No messages yet")
                          : chat.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: chat.unreadCount > 0 ? AppTheme.textPrimary : AppTheme.textSecondary,
                        fontWeight: chat.unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          DateFormat.jm().format(chat.lastMessageTime),
                          style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
                        ),
                        if (chat.unreadCount > 0) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: AppTheme.primarySkyBlue,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${chat.unreadCount}',
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                    onTap: () {
                      Navigator.pushNamed(
                        context,
                        AppRoutes.chatRoom,
                        arguments: {
                          'chatId': chat.id,
                          'otherName': name,
                          'otherId': otherId,
                          'otherAvatar': avatar,
                        },
                      );
                    },
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildFriendsTab(ThemeData theme) {
    final currentUser = FirebaseService.instance.currentUser;
    final loc = LocalizationService.instance;

    return FutureBuilder<List<UserProfile>>(
      future: FirebaseService.instance.getFriendsList(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ShimmerLoader.listSkeleton();
        }

        final friends = snapshot.data ?? [];
        if (friends.isEmpty) {
          return EmptyState(
            icon: Icons.people_outline_rounded,
            title: loc.translate('No Friends Yet'),
            description: loc.translate('Send friend requests to your colleagues or classmates to start chatting!'),
            actionLabel: loc.translate('Add Friend'),
            onAction: () {
              Navigator.pushNamed(context, AppRoutes.searchUsers);
            },
          );
        }

        return ListView.builder(
          itemCount: friends.length,
          itemBuilder: (context, idx) {
            final friend = friends[idx];
            final name = friend.name;
            final avatar = friend.profilePicUrl;
            final online = friend.isOnline;
            final role = friend.role == UserRole.student ? loc.translate('Student') : loc.translate('Employee');
            final org = friend.organization;

            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
              child: ListTile(
                leading: Stack(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundImage: NetworkImage(avatar),
                    ),
                    if (online)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: AppTheme.secondaryLightGreen,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
                title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('$role | $org', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                trailing: IconButton(
                  icon: const Icon(Icons.chat_bubble_outline_rounded, color: AppTheme.primarySkyBlue),
                  onPressed: () {
                    if (currentUser == null) return;
                    final chatId = currentUser.uid.compareTo(friend.uid) < 0
                        ? "${currentUser.uid}_${friend.uid}"
                        : "${friend.uid}_${currentUser.uid}";

                    Navigator.pushNamed(
                      context,
                      AppRoutes.chatRoom,
                      arguments: {
                        'chatId': chatId,
                        'otherName': name,
                        'otherId': friend.uid,
                        'otherAvatar': avatar,
                      },
                    );
                  },
                ),
                onTap: () {
                  Navigator.pushNamed(
                    context,
                    AppRoutes.userProfile,
                    arguments: {
                      'userId': friend.uid,
                    },
                  ).then((_) {
                    setState(() {});
                  });
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRequestsTab(ThemeData theme) {
    return StreamBuilder<List<FriendRequest>>(
      stream: FirebaseService.instance.getFriendRequestsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ShimmerLoader.listSkeleton();
        }

        final requests = snapshot.data ?? [];
        if (requests.isEmpty) {
          return const Center(child: Text('No pending requests.'));
        }

        return ListView.builder(
          itemCount: requests.length,
          itemBuilder: (context, idx) {
            final req = requests[idx];

            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundImage: NetworkImage(req.senderAvatar),
                ),
                title: Text(req.senderName, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('wants to connect with you.'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.check_circle_rounded, color: AppTheme.secondaryLightGreen, size: 28),
                      onPressed: () {
                        context.read<MessageBloc>().add(
                              MessageFriendRequestRespondRequested(
                                requestId: req.id,
                                accept: true,
                              ),
                            );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.cancel_rounded, color: AppTheme.errorRed, size: 28),
                      onPressed: () {
                        context.read<MessageBloc>().add(
                              MessageFriendRequestRespondRequested(
                                requestId: req.id,
                                accept: false,
                              ),
                            );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
