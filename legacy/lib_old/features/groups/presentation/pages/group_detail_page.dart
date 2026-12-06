import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/widgets/shimmer_loader.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/utils/image_helper.dart';
import '../../../../core/services/localization_service.dart';
import '../bloc/group_bloc.dart';

class GroupDetailPage extends StatefulWidget {
  final String groupId;
  final String groupName;

  const GroupDetailPage({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  @override
  State<GroupDetailPage> createState() => _GroupDetailPageState();
}

class _GroupDetailPageState extends State<GroupDetailPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _inviteController = TextEditingController();
  final _annTitleController = TextEditingController();
  final _annContentController = TextEditingController();

  // Media variables for Announcement Dialog
  File? _annSelectedImage;
  File? _annSelectedVideo;

  // Media variables for Poll Dialog
  File? _pollSelectedImage;

  // Poll Form controllers
  final _pollQuestionController = TextEditingController();
  final List<TextEditingController> _pollOptionControllers = [
    TextEditingController(text: 'Option 1'),
    TextEditingController(text: 'Option 2'),
  ];
  String _selectedPollType = 'mood';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    context.read<GroupBloc>().add(GroupPollsFetchRequested(widget.groupId));
  }

  @override
  void dispose() {
    _tabController.dispose();
    _inviteController.dispose();
    _annTitleController.dispose();
    _annContentController.dispose();
    _pollQuestionController.dispose();
    for (var controller in _pollOptionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _showInviteDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Invite Member'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter username or email address of the person you\'d like to invite.'),
              const SizedBox(height: 16),
              TextField(
                controller: _inviteController,
                decoration: const InputDecoration(
                  hintText: 'e.g. sarah_c, john@work.com',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                _inviteController.clear();
                Navigator.pop(context);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (_inviteController.text.trim().isNotEmpty) {
                  context.read<GroupBloc>().add(
                        GroupInviteUserRequested(
                          groupId: widget.groupId,
                          emailOrUsername: _inviteController.text.trim(),
                        ),
                      );
                  _inviteController.clear();
                  Navigator.pop(context);
                }
              },
              child: const Text('Invite'),
            ),
          ],
        );
      },
    );
  }

  void _showCreateAnnouncementDialog() {
    _annSelectedImage = null;
    _annSelectedVideo = null;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Post Announcement 📢'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _annTitleController,
                      decoration: const InputDecoration(hintText: 'Title'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _annContentController,
                      maxLines: 3,
                      decoration: const InputDecoration(hintText: 'Details / Context'),
                    ),
                    const SizedBox(height: 16),

                    // Media Preview in dialog
                    if (_annSelectedImage != null)
                      Container(
                        height: 100,
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          image: DecorationImage(
                            image: kIsWeb
                                ? NetworkImage(_annSelectedImage!.path)
                                : FileImage(_annSelectedImage!) as ImageProvider,
                            fit: BoxFit.cover,
                          ),
                        ),
                      )
                    else if (_annSelectedVideo != null)
                      Container(
                        height: 100,
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Center(
                          child: Icon(Icons.video_library_rounded, color: AppTheme.secondaryLightGreen, size: 36),
                        ),
                      ),

                    // Add Media Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final file = await ImageHelper.pickAndCompress(source: ImageSource.gallery);
                              if (file != null) {
                                setDialogState(() {
                                  _annSelectedImage = file;
                                  _annSelectedVideo = null;
                                });
                              }
                            },
                            icon: const Icon(Icons.add_photo_alternate_rounded, size: 16),
                            label: const Text('Photo', style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final pickedFile = await ImagePicker().pickVideo(source: ImageSource.gallery);
                              if (pickedFile != null) {
                                setDialogState(() {
                                  _annSelectedVideo = File(pickedFile.path);
                                  _annSelectedImage = null;
                                });
                              }
                            },
                            icon: const Icon(Icons.video_call_rounded, size: 16),
                            label: const Text('Video', style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _annTitleController.clear();
                    _annContentController.clear();
                    Navigator.pop(context);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (_annTitleController.text.trim().isNotEmpty && _annContentController.text.trim().isNotEmpty) {
                      context.read<GroupBloc>().add(
                            GroupAnnouncementAdded(
                              groupId: widget.groupId,
                              title: _annTitleController.text.trim(),
                              content: _annContentController.text.trim(),
                              imageUrl: _annSelectedImage != null 
                                  ? "https://images.unsplash.com/photo-1557804506-669a67965ba0?q=80&w=600" 
                                  : null,
                              videoUrl: _annSelectedVideo != null
                                  ? "https://assets.mixkit.co/videos/preview/mixkit-software-developer-working-on-his-computer-34287-large.mp4"
                                  : null,
                            ),
                          );
                      _annTitleController.clear();
                      _annContentController.clear();
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Publish'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showCreatePollDialog() {
    _pollSelectedImage = null;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Create Group Poll 📊'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Question'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _pollQuestionController,
                      decoration: const InputDecoration(hintText: 'Ask your team...'),
                    ),
                    const SizedBox(height: 16),

                    // Poll image preview
                    if (_pollSelectedImage != null)
                      Container(
                        height: 100,
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          image: DecorationImage(
                            image: kIsWeb
                                ? NetworkImage(_pollSelectedImage!.path)
                                : FileImage(_pollSelectedImage!) as ImageProvider,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),

                    // Add Poll Photo Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final file = await ImageHelper.pickAndCompress(source: ImageSource.gallery);
                          if (file != null) {
                            setDialogState(() {
                              _pollSelectedImage = file;
                            });
                          }
                        },
                        icon: const Icon(Icons.add_photo_alternate_rounded, size: 16),
                        label: const Text('Add Cover Photo', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    const Text('Poll Category'),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _selectedPollType,
                      items: const [
                        DropdownMenuItem(value: 'mood', child: Text('Mood Poll 🥱')),
                        DropdownMenuItem(value: 'hr_scenario', child: Text('HR Scenario (Anon) 🏢')),
                        DropdownMenuItem(value: 'employee_vs_management', child: Text('Management Vote 📊')),
                        DropdownMenuItem(value: 'truth_bomb', child: Text('Truth Bomb 💣')),
                        DropdownMenuItem(value: 'weekly_challenge', child: Text('Weekly Challenge 🏆')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            _selectedPollType = val;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Options'),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline_rounded, color: AppTheme.primarySkyBlue),
                          onPressed: () {
                            if (_pollOptionControllers.length < 5) {
                              setDialogState(() {
                                _pollOptionControllers.add(
                                  TextEditingController(text: 'Option ${_pollOptionControllers.length + 1}'),
                                );
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    Column(
                      children: List.generate(_pollOptionControllers.length, (idx) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _pollOptionControllers[idx],
                                ),
                              ),
                              if (_pollOptionControllers.length > 2)
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline_rounded, color: AppTheme.errorRed),
                                  onPressed: () {
                                    setDialogState(() {
                                      _pollOptionControllers.removeAt(idx);
                                    });
                                  },
                                ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _pollQuestionController.clear();
                    Navigator.pop(context);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (_pollQuestionController.text.trim().isNotEmpty) {
                      final options = _pollOptionControllers
                          .map((c) => c.text.trim())
                          .where((t) => t.isNotEmpty)
                          .toList();

                      if (options.length >= 2) {
                        context.read<GroupBloc>().add(
                              GroupPollCreateRequested(
                                groupId: widget.groupId,
                                question: _pollQuestionController.text.trim(),
                                type: _selectedPollType,
                                options: options,
                                imageUrl: _pollSelectedImage != null
                                    ? "https://images.unsplash.com/photo-1460925895917-afdab827c52f?q=80&w=600"
                                    : null,
                              ),
                            );
                        _pollQuestionController.clear();
                        Navigator.pop(context);
                      }
                    }
                  },
                  child: const Text('Post Poll'),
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
    final theme = Theme.of(context);

    final loc = LocalizationService.instance;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(widget.groupName),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: _showInviteDialog,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primarySkyBlue,
          unselectedLabelColor: isDark ? Colors.white60 : AppTheme.textSecondary,
          indicatorColor: AppTheme.primarySkyBlue,
          tabs: [
            Tab(icon: const Icon(Icons.announcement_rounded), text: loc.translate('Announcements')),
            Tab(icon: const Icon(Icons.poll_rounded), text: loc.translate('Games & Polls')),
            Tab(icon: const Icon(Icons.people_rounded), text: loc.translate('Members')),
          ],
        ),
      ),
      body: BlocConsumer<GroupBloc, GroupState>(
        listener: (context, state) {
          if (state is GroupActionSuccess) {
            final type = state.actionType;
            if (type == 'invite') {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Member invitation sent successfully! 🏢'),
                  backgroundColor: AppTheme.secondaryLightGreen,
                ),
              );
            } else if (type == 'announcement') {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Announcement posted to group board! 📢'),
                  backgroundColor: AppTheme.secondaryLightGreen,
                ),
              );
              context.read<GroupBloc>().add(GroupPollsFetchRequested(widget.groupId));
            } else if (type == 'create_poll') {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Poll published successfully! 📊'),
                  backgroundColor: AppTheme.secondaryLightGreen,
                ),
              );
            }
          } else if (state is GroupError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message), backgroundColor: AppTheme.errorRed),
            );
          }
        },
        builder: (context, state) {
          return TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Announcements List
              _buildAnnouncementsTab(theme),

              // Tab 2: Interactive Games & Polls
              _buildPollsTab(theme, state),

              // Tab 3: Members List
              _buildMembersTab(theme),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAnnouncementsTab(ThemeData theme) {
    return FutureBuilder<List<Group>>(
      future: FirebaseService.instance.fetchGroups(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ShimmerLoader.listSkeleton();
        }

        final matchedGroups = snapshot.data?.where((g) => g.id == widget.groupId).toList() ?? [];
        if (matchedGroups.isEmpty) {
          return const Center(child: Text('Group details not found.'));
        }

        final announcements = matchedGroups.first.announcements;

        if (announcements.isEmpty) {
          return EmptyState(
            icon: Icons.announcement_rounded,
            title: 'No Announcements Yet',
            description: 'Important announcements from your company or college network will show here.',
            actionLabel: 'Post Announcement',
            onAction: _showCreateAnnouncementDialog,
          );
        }

        return Scaffold(
          body: ListView.builder(
            itemCount: announcements.length,
            itemBuilder: (context, idx) {
              final ann = announcements[idx];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            ann.creatorName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          Text(
                            DateFormat.yMMMd().format(ann.createdAt),
                            style: TextStyle(color: Colors.grey[500], fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        ann.title,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        ann.content,
                        style: const TextStyle(fontSize: 14, height: 1.4),
                      ),
                      if (ann.imageUrl != null) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            ann.imageUrl!,
                            width: double.infinity,
                            height: 160,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                      if (ann.videoUrl != null) ...[
                        const SizedBox(height: 12),
                        SimulatedVideoPlayer(videoUrl: ann.videoUrl!),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _showCreateAnnouncementDialog,
            backgroundColor: AppTheme.primarySkyBlue,
            icon: const Icon(Icons.add),
            label: const Text('Post Announcement'),
          ),
        );
      },
    );
  }

  Widget _buildPollsTab(ThemeData theme, GroupState state) {
    if (state is GroupLoading) {
      return ShimmerLoader.feedSkeleton();
    }

    if (state is GroupPollsLoaded && state.groupId == widget.groupId) {
      final polls = state.polls;

      if (polls.isEmpty) {
        return EmptyState(
          icon: Icons.poll_rounded,
          title: 'No Active Polls',
          description: 'Create interactive polls (Mood Poll, HR Scenario, Truth Bomb) to gather feedback.',
          actionLabel: 'Create Poll',
          onAction: _showCreatePollDialog,
        );
      }

      return Scaffold(
        body: ListView.builder(
          itemCount: polls.length,
          itemBuilder: (context, idx) {
            final poll = polls[idx];
            final currentUser = FirebaseService.instance.currentUser;

            // Determine if current user voted
            String? votedOption;
            int totalVotes = 0;
            for (var opt in poll.votes.keys) {
              final votersList = poll.votes[opt] ?? [];
              totalVotes += votersList.length;
              if (votersList.contains(currentUser?.uid)) {
                votedOption = opt;
              }
            }

            final hasVoted = votedOption != null;

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badge category info
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primarySkyBlue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        poll.type.toUpperCase().replaceAll('_', ' '),
                        style: const TextStyle(
                          fontSize: 9,
                          color: AppTheme.primarySkyBlue,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Poll cover photo
                    if (poll.imageUrl != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          poll.imageUrl!,
                          width: double.infinity,
                          height: 140,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Question
                    Text(
                      poll.question,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),

                    // Options list
                    Column(
                      children: poll.options.map((opt) {
                        final votesList = poll.votes[opt] ?? [];
                        final optVotes = votesList.length;
                        final percentage = totalVotes == 0 ? 0.0 : (optVotes / totalVotes);

                        if (hasVoted) {
                          // Show results view
                          final isUserChoice = votedOption == opt;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6.0),
                            child: Stack(
                              children: [
                                // Progress Background bar
                                Container(
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                FractionallySizedBox(
                                  widthFactor: percentage,
                                  child: Container(
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: (isUserChoice ? AppTheme.primarySkyBlue : AppTheme.secondaryLightGreen).withOpacity(0.3),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                                Container(
                                  height: 40,
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        opt,
                                        style: TextStyle(
                                          fontWeight: isUserChoice ? FontWeight.bold : FontWeight.normal,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        '${(percentage * 100).toStringAsFixed(0)}% ($optVotes)',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        } else {
                          // Interactive voting button
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: () {
                                  context.read<GroupBloc>().add(
                                        GroupPollVoteRequested(
                                          pollId: poll.id,
                                          option: opt,
                                        ),
                                      );
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: Text(opt, style: const TextStyle(fontSize: 13)),
                              ),
                            ),
                          );
                        }
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showCreatePollDialog,
          backgroundColor: AppTheme.secondaryLightGreen,
          icon: const Icon(Icons.add),
          label: const Text('Create Poll'),
        ),
      );
    }

    return const Center(child: Text('Loading polls...'));
  }

  Widget _buildMembersTab(ThemeData theme) {
    return FutureBuilder<List<UserProfile>>(
      future: FirebaseService.instance.fetchGroupMembers(widget.groupId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ShimmerLoader.listSkeleton();
        }

        final members = snapshot.data ?? [];
        if (members.isEmpty) {
          return const Center(child: Text('No members in this network yet.'));
        }

        return Scaffold(
          body: ListView.builder(
            itemCount: members.length,
            itemBuilder: (context, idx) {
              final member = members[idx];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: NetworkImage(member.profilePicUrl),
                  ),
                  title: Text(
                    member.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${member.username} • Age: ${member.age} • ${member.role == UserRole.student ? "🎓 Student" : "🏢 Employee"}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySkyBlue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      member.organization,
                      style: const TextStyle(fontSize: 10, color: AppTheme.primarySkyBlue, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              );
            },
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _showInviteDialog,
            backgroundColor: AppTheme.primarySkyBlue,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Add Member'),
          ),
        );
      },
    );
  }
}

class SimulatedVideoPlayer extends StatefulWidget {
  final String videoUrl;
  const SimulatedVideoPlayer({super.key, required this.videoUrl});

  @override
  State<SimulatedVideoPlayer> createState() => _SimulatedVideoPlayerState();
}

class _SimulatedVideoPlayerState extends State<SimulatedVideoPlayer> {
  bool _isPlaying = false;
  double _playbackProgress = 0.35;
  bool _isMuted = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 180,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1F1C2C), Color(0xFF928DAB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Center(
                child: Opacity(
                  opacity: 0.15,
                  child: Icon(Icons.video_library_rounded, size: 90, color: Colors.white),
                ),
              ),
            ),
            
            GestureDetector(
              onTap: () {
                setState(() {
                  _isPlaying = !_isPlaying;
                });
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ),

            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                color: Colors.black.withOpacity(0.6),
                child: Row(
                  children: [
                    Text(
                      _formatDuration((_playbackProgress * 45).toInt()),
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                    Expanded(
                      child: Slider(
                        value: _playbackProgress,
                        onChanged: (val) {
                          setState(() {
                            _playbackProgress = val;
                          });
                        },
                      ),
                    ),
                    const Text('00:45', style: TextStyle(color: Colors.white30, fontSize: 10)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
