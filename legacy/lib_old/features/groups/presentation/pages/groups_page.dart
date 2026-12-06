import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/widgets/shimmer_loader.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/services/localization_service.dart';
import '../bloc/group_bloc.dart';

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});

  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _nameController = TextEditingController();
  final _searchController = TextEditingController();
  String _selectedType = 'Office/Company';
  List<Group> _allGroups = [];
  bool _isLoadingAll = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    context.read<GroupBloc>().add(GroupLoadRequested());
    _loadAllGroups();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAllGroups() async {
    if (mounted) {
      setState(() {
        _isLoadingAll = true;
      });
    }
    try {
      final list = await FirebaseService.instance.fetchAllGroups();
      if (mounted) {
        setState(() {
          _allGroups = list;
        });
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isLoadingAll = false;
      });
    }
  }

  void _showCreateGroupDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Create New Network Group'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Group Name'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Stanford CS 2026, HR TechSphere',
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Network Type'),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _selectedType,
                    items: ['College', 'School', 'Office/Company']
                        .map((type) => DropdownMenuItem(value: type, child: Text(type)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          _selectedType = val;
                        });
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _nameController.clear();
                    Navigator.pop(context);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (_nameController.text.trim().isNotEmpty) {
                      context.read<GroupBloc>().add(
                            GroupCreateRequested(
                              name: _nameController.text.trim(),
                              type: _selectedType,
                            ),
                          );
                      _nameController.clear();
                      Navigator.pop(context);
                      // Wait briefly then refresh all
                      Future.delayed(const Duration(milliseconds: 1500), () => _loadAllGroups());
                    }
                  },
                  child: const Text('Create'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseService.instance.currentUser;
    final theme = Theme.of(context);
    final loc = LocalizationService.instance;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Glassmorphism design look tab bar selector
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            color: theme.scaffoldBackgroundColor,
            child: TabBar(
              controller: _tabController,
              labelColor: AppTheme.primarySkyBlue,
              unselectedLabelColor: isDark ? Colors.white60 : AppTheme.textSecondary,
              indicatorColor: AppTheme.primarySkyBlue,
              indicatorSize: TabBarIndicatorSize.tab,
              tabs: [
                Tab(icon: const Icon(Icons.hub_rounded), text: loc.translate('My Groups')),
                Tab(icon: const Icon(Icons.explore_rounded), text: loc.translate('Explore Networks')),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: My Networks
                _buildMyGroupsTab(),

                // Tab 2: Explore Networks
                _buildExploreGroupsTab(currentUser),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.primarySkyBlue,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: _showCreateGroupDialog,
        child: const Icon(Icons.group_add_rounded, size: 28),
      ),
    );
  }

  Widget _buildMyGroupsTab() {
    return BlocBuilder<GroupBloc, GroupState>(
      buildWhen: (prev, curr) => curr is GroupLoading || curr is GroupsLoaded || curr is GroupError,
      builder: (context, state) {
        if (state is GroupLoading) {
          return ShimmerLoader.listSkeleton();
        }

        if (state is GroupError) {
          return ErrorView(
            message: state.message,
            onRetry: () => context.read<GroupBloc>().add(GroupLoadRequested()),
          );
        }

        if (state is GroupsLoaded) {
          final groups = state.groups;

          if (groups.isEmpty) {
            return EmptyState(
              icon: Icons.business_rounded,
              title: 'No Network Groups',
              description: 'You haven\'t joined or created any groups yet. Create one or ask for an invite!',
              actionLabel: 'Create Group',
              onAction: _showCreateGroupDialog,
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              context.read<GroupBloc>().add(GroupLoadRequested());
              _loadAllGroups();
            },
            child: ListView.builder(
              itemCount: groups.length,
              itemBuilder: (context, idx) {
                final group = groups[idx];
                final isCollege = group.type == 'College' || group.type == 'School';

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (isCollege ? AppTheme.secondaryLightGreen : AppTheme.primarySkyBlue).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isCollege ? Icons.school_rounded : Icons.business_rounded,
                        color: isCollege ? AppTheme.secondaryLightGreen : AppTheme.primarySkyBlue,
                      ),
                    ),
                    title: Text(
                      group.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${group.type} • ${group.members.length} members',
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.pushNamed(
                        context,
                        AppRoutes.groupDetail,
                        arguments: {
                          'groupId': group.id,
                          'groupName': group.name,
                        },
                      ).then((_) {
                        context.read<GroupBloc>().add(GroupLoadRequested());
                        _loadAllGroups();
                      });
                    },
                  ),
                );
              },
            ),
          );
        }

        return const SizedBox();
      },
    );
  }

  Widget _buildExploreGroupsTab(UserProfile? currentUser) {
    final filtered = _allGroups.where((g) {
      final nameMatches = g.name.toLowerCase().contains(_searchQuery.toLowerCase());
      final typeMatches = g.type.toLowerCase().contains(_searchQuery.toLowerCase());
      return nameMatches || typeMatches;
    }).toList();

    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search schools, colleges, offices...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        setState(() {
                          _searchController.clear();
                          _searchQuery = '';
                        });
                      },
                    )
                  : null,
            ),
            onChanged: (val) {
              setState(() {
                _searchQuery = val;
              });
            },
          ),
        ),

        Expanded(
          child: _isLoadingAll
              ? ShimmerLoader.listSkeleton()
              : filtered.isEmpty
                  ? EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No Networks Found',
                      description: 'We couldn\'t find any networks matching your query. Create one instead!',
                      actionLabel: 'Create Group',
                      onAction: _showCreateGroupDialog,
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final group = filtered[idx];
                        final isMember = group.members.contains(currentUser?.uid);
                        final isCollege = group.type == 'College' || group.type == 'School';

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                          child: ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: (isCollege ? AppTheme.secondaryLightGreen : AppTheme.primarySkyBlue).withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isCollege ? Icons.school_rounded : Icons.business_rounded,
                                color: isCollege ? AppTheme.secondaryLightGreen : AppTheme.primarySkyBlue,
                              ),
                            ),
                            title: Text(
                              group.name,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              '${group.type} • ${group.members.length} members',
                              style: const TextStyle(color: AppTheme.textSecondary),
                            ),
                            trailing: isMember
                                ? Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppTheme.secondaryLightGreen.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      'Joined',
                                      style: TextStyle(
                                        color: AppTheme.secondaryLightGreen,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  )
                                : ElevatedButton(
                                    onPressed: () async {
                                      try {
                                        await FirebaseService.instance.joinGroup(group.id);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Joined ${group.name}! 🚀'),
                                            backgroundColor: AppTheme.secondaryLightGreen,
                                          ),
                                        );
                                        context.read<GroupBloc>().add(GroupLoadRequested());
                                        _loadAllGroups();
                                      } catch (e) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Failed to join: $e'), backgroundColor: AppTheme.errorRed),
                                        );
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      minimumSize: Size.zero,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text('Join', style: TextStyle(fontSize: 12)),
                                  ),
                            onTap: isMember
                                ? () {
                                    Navigator.pushNamed(
                                      context,
                                      AppRoutes.groupDetail,
                                      arguments: {
                                        'groupId': group.id,
                                        'groupName': group.name,
                                      },
                                    ).then((_) {
                                      context.read<GroupBloc>().add(GroupLoadRequested());
                                      _loadAllGroups();
                                    });
                                  }
                                : null,
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
