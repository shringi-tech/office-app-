import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/widgets/shimmer_loader.dart';

class SearchUsersPage extends StatefulWidget {
  const SearchUsersPage({super.key});

  @override
  State<SearchUsersPage> createState() => _SearchUsersPageState();
}

class _SearchUsersPageState extends State<SearchUsersPage> {
  final _searchController = TextEditingController();
  List<UserProfile> _users = [];
  Map<String, String?> _requestStatuses = {};
  bool _isLoading = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _performSearch();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final results = await FirebaseService.instance.searchAllUsers(_searchQuery);
      final Map<String, String?> statuses = {};
      for (final u in results) {
        statuses[u.uid] = await FirebaseService.instance.getFriendRequestStatus(u.uid);
      }
      
      if (mounted) {
        setState(() {
          _users = results;
          _requestStatuses = statuses;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleFriendAction(UserProfile targetUser) async {
    final currentStatus = _requestStatuses[targetUser.uid];
    
    try {
      if (currentStatus == 'none' || currentStatus == null) {
        await FirebaseService.instance.sendFriendRequest(targetUser.email);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Friend request sent to ${targetUser.name}! 🤝'),
            backgroundColor: AppTheme.secondaryLightGreen,
          ),
        );
      } else if (currentStatus == 'friends') {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Unfriend?'),
            content: Text('Are you sure you want to remove ${targetUser.name} from your friends list?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Remove'),
              ),
            ],
          ),
        );
        if (confirm == true) {
          await FirebaseService.instance.removeFriend(targetUser.uid);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Connection removed.')),
          );
        } else {
          return;
        }
      }
      _performSearch();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Search People',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          // Search Field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              style: TextStyle(color: isDark ? Colors.white : AppTheme.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search by name, username, or email...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          setState(() {
                            _searchController.clear();
                            _searchQuery = '';
                          });
                          _performSearch();
                        },
                      )
                    : null,
              ),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val;
                });
                _performSearch();
              },
            ),
          ),

          // User list
          Expanded(
            child: _isLoading
                ? ShimmerLoader.listSkeleton()
                : _users.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.search_off_rounded, size: 64, color: Colors.grey[300]),
                            const SizedBox(height: 12),
                            const Text(
                              'No users found',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: _users.length,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemBuilder: (context, index) {
                          final user = _users[index];
                          final status = _requestStatuses[user.uid] ?? 'none';
                          
                          // Style action button depending on state
                          Widget actionWidget;
                          if (status == 'friends') {
                            actionWidget = OutlinedButton(
                              onPressed: () => _toggleFriendAction(user),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppTheme.primarySkyBlue),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                minimumSize: Size.zero,
                              ),
                              child: const Text(
                                'Friends 🤝',
                                style: TextStyle(fontSize: 12, color: AppTheme.primarySkyBlue, fontWeight: FontWeight.bold),
                              ),
                            );
                          } else if (status == 'sent_pending') {
                            actionWidget = ElevatedButton(
                              onPressed: null, // Disable
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.grey[200],
                                foregroundColor: Colors.black54,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                minimumSize: Size.zero,
                              ),
                              child: const Text(
                                'Requested',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            );
                          } else if (status == 'received_pending') {
                            actionWidget = ElevatedButton(
                              onPressed: () {
                                Navigator.pushNamed(
                                  context,
                                  AppRoutes.userProfile,
                                  arguments: {'userId': user.uid},
                                ).then((_) => _performSearch());
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.secondaryLightGreen,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                minimumSize: Size.zero,
                              ),
                              child: const Text(
                                'Respond',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            );
                          } else {
                            actionWidget = ElevatedButton(
                              onPressed: () => _toggleFriendAction(user),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primarySkyBlue,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                minimumSize: Size.zero,
                              ),
                              child: const Text(
                                'Add',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            );
                          }

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
                            child: ListTile(
                              leading: Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundImage: NetworkImage(user.profilePicUrl),
                                  ),
                                  if (user.isOnline)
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
                              title: Text(
                                user.name,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.username,
                                    style: const TextStyle(color: AppTheme.primarySkyBlue, fontSize: 13),
                                  ),
                                  Text(
                                    '${user.role == UserRole.student ? "🎓 Student" : "🏢 Employee"} | ${user.organization}',
                                    style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                                  ),
                                ],
                              ),
                              trailing: actionWidget,
                              onTap: () {
                                Navigator.pushNamed(
                                  context,
                                  AppRoutes.userProfile,
                                  arguments: {'userId': user.uid},
                                ).then((_) => _performSearch());
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
