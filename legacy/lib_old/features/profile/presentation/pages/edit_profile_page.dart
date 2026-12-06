import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/services/localization_service.dart';
import '../../../../core/utils/image_helper.dart';
import '../../../../main.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();
  final _orgController = TextEditingController();
  final _emailController = TextEditingController();
  File? _avatarImage;

  // Settings states
  bool _notificationsEnabled = true;
  bool _darkThemeEnabled = false;
  bool _privateAccount = false;
  bool _isSaving = false;

  // Activity Log states
  int _activitySubIndex = 0;
  List<Post> _myPosts = [];
  List<Confession> _myConfessions = [];
  List<Post> _likedPosts = [];
  List<Post> _commentedPosts = [];
  bool _isLoadingActivity = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 1 && !mounted) return;
      if (_tabController.index == 1) {
        _loadActivityData();
      }
    });
    
    _darkThemeEnabled = MyApp.themeNotifier.value == ThemeMode.dark;
    
    // Load current values
    final user = FirebaseService.instance.currentUser;
    if (user != null) {
      _nameController.text = user.name;
      _usernameController.text = user.username;
      _bioController.text = user.bio;
      _orgController.text = user.organization;
      _emailController.text = user.email;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    _orgController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final file = await ImageHelper.pickAndCompress(source: ImageSource.gallery);
    if (file != null) {
      setState(() {
        _avatarImage = file;
      });
    }
  }

  Future<void> _saveProfile() async {
    setState(() {
      _isSaving = true;
    });

    try {
      await FirebaseService.instance.updateProfile(
        name: _nameController.text.trim(),
        username: _usernameController.text.trim(),
        bio: _bioController.text.trim(),
        organization: _orgController.text.trim(),
        email: _emailController.text.trim(),
        avatarFile: _avatarImage,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: AppTheme.secondaryLightGreen,
        ),
      );
      // Reload auth state
      context.read<AuthBloc>().add(AuthCheckStatus());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e'), backgroundColor: AppTheme.errorRed),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = FirebaseService.instance.currentUser;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(LocalizationService.instance.translate('My Profile')),
        actions: [
          IconButton(
            icon: const Icon(Icons.check_rounded, color: AppTheme.primarySkyBlue),
            onPressed: _isSaving ? null : _saveProfile,
          ),
        ],
      ),
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthUnauthenticated) {
            Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (route) => false);
          }
        },
        child: Column(
          children: [
            // User Header Cards Info
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: _pickAvatar,
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundImage: _avatarImage != null 
                              ? (kIsWeb ? NetworkImage(_avatarImage!.path) : FileImage(_avatarImage!)) as ImageProvider
                              : NetworkImage(user?.profilePicUrl ?? 'https://api.dicebear.com/7.x/bottts/png?seed=Demo'),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: AppTheme.primarySkyBlue,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Loading Name',
                          style: theme.textTheme.headlineMedium?.copyWith(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          user?.username ?? '@username',
                          style: const TextStyle(color: AppTheme.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Role: ${user?.role == UserRole.employee ? "🏢 Employee" : "🎓 Student"}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            TabBar(
              controller: _tabController,
              labelColor: AppTheme.primarySkyBlue,
              unselectedLabelColor: AppTheme.textSecondary,
              indicatorColor: AppTheme.primarySkyBlue,
              tabs: [
                Tab(icon: const Icon(Icons.edit_note_rounded), text: LocalizationService.instance.translate('Edit info')),
                Tab(icon: const Icon(Icons.grid_on_rounded), text: LocalizationService.instance.translate('My Activity')),
                Tab(icon: const Icon(Icons.settings_suggest_rounded), text: LocalizationService.instance.translate('Settings')),
              ],
            ),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: Edit Details Form
                  _buildEditDetailsTab(theme),

                  // Tab 2: Activity Log (My Posts & My Confessions)
                  _buildActivityTab(theme),

                  // Tab 3: Settings Panel
                  _buildSettingsTab(theme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditDetailsTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Display Name', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(controller: _nameController),
          const SizedBox(height: 16),
          const Text('Username handle', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(controller: _usernameController),
          const SizedBox(height: 16),
          const Text('Bio description', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(controller: _bioController, maxLines: 2),
          const SizedBox(height: 16),
          const Text('Email Address', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _emailController,
            decoration: const InputDecoration(
              filled: true,
            ),
          ),
          const SizedBox(height: 16),
          const Text('Organization / Network (College/Company)', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(controller: _orgController),
          const SizedBox(height: 24),
          if (_isSaving)
            const Center(child: CircularProgressIndicator())
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saveProfile,
                child: const Text('Save Details'),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _loadActivityData() async {
    if (!mounted) return;
    setState(() {
      _isLoadingActivity = true;
    });
    try {
      final posts = await FirebaseService.instance.fetchUserPosts();
      final confessions = await FirebaseService.instance.fetchUserPrivateConfessions();
      final liked = await FirebaseService.instance.fetchUserLikedPosts();
      final commented = await FirebaseService.instance.fetchUserCommentedPosts();
      if (mounted) {
        setState(() {
          _myPosts = posts;
          _myConfessions = confessions;
          _likedPosts = liked;
          _commentedPosts = commented;
          _isLoadingActivity = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingActivity = false;
        });
      }
    }
  }

  Widget _buildActivityTab(ThemeData theme) {
    if (_isLoadingActivity) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primarySkyBlue),
        ),
      );
    }

    return Column(
      children: [
        // Sub-tabs row
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 12.0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildSubTabButton('My Posts', 0),
                _buildSubTabButton('My Confessions', 1),
                _buildSubTabButton('Liked Posts', 2),
                _buildSubTabButton('My Comments', 3),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadActivityData,
            child: _buildActiveSubTabContent(theme),
          ),
        ),
      ],
    );
  }

  Widget _buildSubTabButton(String label, int index) {
    final isSelected = _activitySubIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: ChoiceChip(
        label: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppTheme.textSecondary,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
        selected: isSelected,
        selectedColor: AppTheme.primarySkyBlue,
        backgroundColor: Theme.of(context).brightness == Brightness.dark ? Colors.white10 : Colors.grey[100],
        onSelected: (selected) {
          if (selected) {
            setState(() {
              _activitySubIndex = index;
            });
          }
        },
      ),
    );
  }

  Widget _buildActiveSubTabContent(ThemeData theme) {
    switch (_activitySubIndex) {
      case 0:
        return _buildMyPostsList(theme);
      case 1:
        return _buildMyConfessionsList(theme);
      case 2:
        return _buildLikedPostsList(theme);
      case 3:
        return _buildCommentedPostsList(theme);
      default:
        return const SizedBox();
    }
  }

  Widget _buildMyPostsList(ThemeData theme) {
    if (_myPosts.isEmpty) {
      return _buildEmptyActivityState('No posts shared yet.');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _myPosts.length,
      itemBuilder: (context, index) {
        final post = _myPosts[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[200]!),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Shared by You',
                      style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primarySkyBlue, fontSize: 12),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.errorRed, size: 20),
                      onPressed: () => _confirmDeletePost(post.id),
                    ),
                  ],
                ),
                Text(post.text, style: const TextStyle(fontSize: 14)),
                if (post.imageUrl != null) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(post.imageUrl!, height: 150, width: double.infinity, fit: BoxFit.cover),
                  ),
                ],
                if (post.videoUrl != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    height: 150,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Center(
                      child: Icon(Icons.play_circle_outline_rounded, color: Colors.white, size: 40),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDeletePost(String postId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Post?'),
        content: const Text('Are you sure you want to permanently delete this post from the feed?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseService.instance.deletePost(postId);
      _loadActivityData();
    }
  }

  Widget _buildMyConfessionsList(ThemeData theme) {
    if (_myConfessions.isEmpty) {
      return _buildEmptyActivityState('No saved confessions found.');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _myConfessions.length,
      itemBuilder: (context, index) {
        final confession = _myConfessions[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[200]!),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundImage: NetworkImage(confession.avatarUrl),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Private Activity Record 🎭',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.secondaryLightGreen),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.errorRed, size: 20),
                      onPressed: () => _confirmDeleteConfession(confession.id),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  confession.text,
                  style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteConfession(String confessionId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Confession Record?'),
        content: const Text('This will delete the confession from the network feed and your activity log.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseService.instance.deleteConfession(confessionId);
      _loadActivityData();
    }
  }

  Widget _buildLikedPostsList(ThemeData theme) {
    if (_likedPosts.isEmpty) {
      return _buildEmptyActivityState('No liked posts yet.');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _likedPosts.length,
      itemBuilder: (context, index) {
        final post = _likedPosts[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[200]!),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundImage: NetworkImage(post.userProfilePic),
                    ),
                    const SizedBox(width: 8),
                    Text(post.userName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    const Spacer(),
                    const Icon(Icons.favorite_rounded, color: AppTheme.errorRed, size: 18),
                  ],
                ),
                const SizedBox(height: 8),
                Text(post.text, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCommentedPostsList(ThemeData theme) {
    if (_commentedPosts.isEmpty) {
      return _buildEmptyActivityState('No commented posts yet.');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _commentedPosts.length,
      itemBuilder: (context, index) {
        final post = _commentedPosts[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[200]!),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundImage: NetworkImage(post.userProfilePic),
                    ),
                    const SizedBox(width: 8),
                    Text(post.userName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    const Spacer(),
                    const Icon(Icons.comment_rounded, color: AppTheme.primarySkyBlue, size: 18),
                  ],
                ),
                const SizedBox(height: 8),
                Text(post.text, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyActivityState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_rounded, size: 48, color: Colors.grey[300]),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTab(ThemeData theme) {
    final loc = LocalizationService.instance;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        SwitchListTile.adaptive(
          title: Text(loc.translate('Push Notifications')),
          subtitle: const Text('Receive witty Zomato-style notifications'),
          value: _notificationsEnabled,
          activeColor: AppTheme.primarySkyBlue,
          onChanged: (val) {
            setState(() {
              _notificationsEnabled = val;
            });
          },
        ),
        const Divider(),
        SwitchListTile.adaptive(
          title: Text(loc.translate('Dark Mode')),
          subtitle: const Text('Switch interface coloring theme'),
          value: _darkThemeEnabled,
          activeColor: AppTheme.primarySkyBlue,
          onChanged: (val) {
            setState(() {
              _darkThemeEnabled = val;
            });
            MyApp.themeNotifier.value = val ? ThemeMode.dark : ThemeMode.light;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Theme settings updated!')),
            );
          },
        ),
        const Divider(),
        SwitchListTile.adaptive(
          title: Text(loc.translate('Private Profile')),
          subtitle: const Text('Restrict messages to verified friends only'),
          value: _privateAccount,
          activeColor: AppTheme.primarySkyBlue,
          onChanged: (val) {
            setState(() {
              _privateAccount = val;
            });
          },
        ),
        const Divider(),

        // Language Selector Dropdown
        ListTile(
          leading: const Icon(Icons.language_rounded, color: AppTheme.primarySkyBlue),
          title: Text(loc.translate('App Language')),
          subtitle: Text(loc.currentLanguage),
          trailing: DropdownButton<String>(
            value: loc.currentLanguage,
            underline: const SizedBox(),
            icon: const Icon(Icons.arrow_drop_down_rounded),
            items: loc.supportedLanguages.map((String lang) {
              return DropdownMenuItem<String>(
                value: lang,
                child: Text(lang),
              );
            }).toList(),
            onChanged: (String? newVal) {
              if (newVal != null) {
                setState(() {
                  loc.setLanguage(newVal);
                });
                MyApp.languageNotifier.value = newVal;
              }
            },
          ),
        ),
        const Divider(),

        const SizedBox(height: 32),

        // Session Actions
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    context.read<AuthBloc>().add(AuthLogoutRequested());
                  },
                  icon: const Icon(Icons.logout_rounded, color: AppTheme.primarySkyBlue),
                  label: Text(loc.translate('Logout Session')),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () {
                    // Confirm delete dialog
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text('${loc.translate('Delete Account')}?'),
                        content: const Text('Warning: This action is permanent. All your profile settings, posts, and details will be deleted.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
                            onPressed: () {
                              Navigator.pop(context);
                              context.read<AuthBloc>().add(AuthDeleteAccountRequested());
                            },
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.delete_forever_rounded, color: AppTheme.errorRed),
                  label: Text(loc.translate('Delete Account'), style: const TextStyle(color: AppTheme.errorRed)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
