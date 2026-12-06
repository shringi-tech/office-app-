import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/firebase_service.dart';

class UserProfilePage extends StatefulWidget {
  final String userId;
  const UserProfilePage({super.key, required this.userId});

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> with SingleTickerProviderStateMixin {
  UserProfile? _user;
  List<Post> _posts = [];
  String _relationStatus = 'none'; // friends, sent_pending, received_pending, none
  String? _pendingRequestId;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final userProfile = await FirebaseService.instance.getOtherUserProfile(widget.userId);
      if (userProfile == null) {
        throw Exception("User not found");
      }
      
      final userPosts = await FirebaseService.instance.fetchPostsByUserId(widget.userId);
      final status = await FirebaseService.instance.getFriendRequestStatus(widget.userId);
      
      // If there is a pending request received, find its ID to respond
      String? reqId;
      if (status == 'received_pending') {
        final requests = await FirebaseService.instance.getFriendRequestsStream().first;
        final matchingReq = requests.cast<FriendRequest?>().firstWhere(
          (r) => r != null && r.senderId == widget.userId,
          orElse: () => null,
        );
        reqId = matchingReq?.id;
      } else if (status == 'sent_pending') {
        // Find if we sent a request (just in case we want to support cancelling, or for reference)
        final requests = await FirebaseService.instance.getFriendRequestsStream().first;
        final matchingReq = requests.cast<FriendRequest?>().firstWhere(
          (r) => r != null && r.receiverId == widget.userId,
          orElse: () => null,
        );
        reqId = matchingReq?.id;
      }

      if (mounted) {
        setState(() {
          _user = userProfile;
          _posts = userPosts;
          _relationStatus = status ?? 'none';
          _pendingRequestId = reqId;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load profile: $e'), backgroundColor: AppTheme.errorRed),
        );
      }
    }
  }

  Future<void> _sendFriendRequest() async {
    if (_user == null) return;
    try {
      await FirebaseService.instance.sendFriendRequest(_user!.email);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Friend request sent! 🤝'),
          backgroundColor: AppTheme.secondaryLightGreen,
        ),
      );
      _loadProfileData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: AppTheme.errorRed),
      );
    }
  }

  Future<void> _respondRequest(bool accept) async {
    if (_pendingRequestId == null) return;
    try {
      await FirebaseService.instance.respondToFriendRequest(_pendingRequestId!, accept);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(accept ? 'Friend request accepted! 🤝' : 'Friend request declined.'),
          backgroundColor: AppTheme.secondaryLightGreen,
        ),
      );
      _loadProfileData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.errorRed),
      );
    }
  }

  Future<void> _unfriend() async {
    if (_user == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Friend?'),
        content: Text('Are you sure you want to remove ${_user!.name} from your friends list?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirebaseService.instance.removeFriend(_user!.uid);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Friend removed.')),
        );
        _loadProfileData();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.errorRed),
        );
      }
    }
  }

  void _navigateToChat() {
    if (_user == null) return;
    final currentUser = FirebaseService.instance.currentUser;
    if (currentUser == null) return;
    
    final chatId = currentUser.uid.compareTo(_user!.uid) < 0
        ? "${currentUser.uid}_${_user!.uid}"
        : "${_user!.uid}_${currentUser.uid}";

    Navigator.pushNamed(
      context,
      AppRoutes.chatRoom,
      arguments: {
        'chatId': chatId,
        'otherName': _user!.name,
        'otherId': _user!.uid,
        'otherAvatar': _user!.profilePicUrl,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primarySkyBlue),
          ),
        ),
      );
    }

    if (_user == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('User profile could not be loaded.')),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          _user!.username,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfileData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Section
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Row(
                  children: [
                    // Avatar
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 44,
                          backgroundImage: NetworkImage(_user!.profilePicUrl),
                        ),
                        if (_user!.isOnline)
                          Positioned(
                            right: 2,
                            bottom: 2,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: AppTheme.secondaryLightGreen,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 24),
                    
                    // Stats Column
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildStatColumn('Posts', _posts.length.toString()),
                          _buildStatColumn('Friends', _user!.friends.length.toString()),
                          _buildStatColumn('Role', _user!.role == UserRole.student ? 'Student' : 'Staff'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Bio details
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _user!.name,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    
                    // Organization Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primarySkyBlue.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.primarySkyBlue.withOpacity(0.15)),
                      ),
                      child: Text(
                        _user!.organization,
                        style: const TextStyle(
                          color: AppTheme.primarySkyBlue,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    
                    Text(
                      _user!.bio,
                      style: TextStyle(color: isDark ? Colors.white70 : AppTheme.textPrimary, height: 1.4),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Dynamic Action Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: _buildActionButtonsRow(),
              ),

              const SizedBox(height: 24),
              const Divider(height: 1),

              // Post Grid Header
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Center(
                  child: Icon(Icons.grid_on_rounded, color: AppTheme.primarySkyBlue),
                ),
              ),
              const Divider(height: 1),

              // Posts Grid (Instagram style)
              _posts.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(48.0),
                        child: Column(
                          children: [
                            Icon(Icons.photo_library_outlined, size: 48, color: Colors.grey[300]),
                            const SizedBox(height: 8),
                            const Text(
                              'No Posts Yet',
                              style: TextStyle(color: AppTheme.textSecondary, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    )
                  : GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 2.0,
                        mainAxisSpacing: 2.0,
                      ),
                      itemCount: _posts.length,
                      itemBuilder: (context, idx) {
                        final post = _posts[idx];
                        
                        return GestureDetector(
                          onTap: () => _showPostDetailModal(post),
                          child: Container(
                            color: Colors.grey[100],
                            child: post.imageUrl != null
                                ? Image.network(post.imageUrl!, fit: BoxFit.cover)
                                : Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          AppTheme.primarySkyBlue.withOpacity(0.4),
                                          AppTheme.secondaryLightGreen.withOpacity(0.4)
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                    padding: const EdgeInsets.all(8),
                                    alignment: Alignment.center,
                                    child: Text(
                                      post.text,
                                      maxLines: 4,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                          ),
                        );
                      },
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatColumn(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtonsRow() {
    if (_relationStatus == 'friends') {
      return Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _navigateToChat,
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
              label: const Text('Message'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primarySkyBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: _unfriend,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppTheme.errorRed),
              foregroundColor: AppTheme.errorRed,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Unfriend'),
          ),
        ],
      );
    } else if (_relationStatus == 'sent_pending') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: null, // Disabled
          icon: const Icon(Icons.check, size: 16),
          label: const Text('Friend Request Sent'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.grey[200],
            foregroundColor: Colors.black54,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );
    } else if (_relationStatus == 'received_pending') {
      return Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => _respondRequest(true),
              icon: const Icon(Icons.check_circle_rounded, size: 16),
              label: const Text('Accept'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.secondaryLightGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _respondRequest(false),
              icon: const Icon(Icons.cancel_outlined, size: 16),
              label: const Text('Decline'),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppTheme.errorRed),
                foregroundColor: AppTheme.errorRed,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      );
    } else {
      // none
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: _sendFriendRequest,
          icon: const Icon(Icons.person_add_rounded, size: 16),
          label: const Text('Add Friend'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primarySkyBlue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );
    }
  }

  void _showPostDetailModal(Post post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.6,
        builder: (context, scrollController) {
          return UserPostDetailBottomSheet(post: post, scrollController: scrollController);
        },
      ),
    );
  }
}

class UserPostDetailBottomSheet extends StatefulWidget {
  final Post post;
  final ScrollController scrollController;
  const UserPostDetailBottomSheet({super.key, required this.post, required this.scrollController});

  @override
  State<UserPostDetailBottomSheet> createState() => _UserPostDetailBottomSheetState();
}

class _UserPostDetailBottomSheetState extends State<UserPostDetailBottomSheet> {
  final _commentController = TextEditingController();
  List<Comment> _comments = [];
  bool _isLoading = true;
  bool _isPosting = false;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    try {
      final list = await FirebaseService.instance.fetchComments(widget.post.id);
      if (mounted) {
        setState(() {
          _comments = list;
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

  Future<void> _postComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;
    
    setState(() {
      _isPosting = true;
    });

    try {
      final comment = await FirebaseService.instance.addComment(widget.post.id, text);
      if (mounted) {
        setState(() {
          _comments.add(comment);
          _commentController.clear();
          _isPosting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isPosting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to post comment: $e'), backgroundColor: AppTheme.errorRed),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag Handle
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),

          // Header
          ListTile(
            leading: CircleAvatar(
              backgroundImage: NetworkImage(widget.post.userProfilePic),
            ),
            title: Text(widget.post.userName, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(DateFormat.yMMMd().format(widget.post.createdAt), style: const TextStyle(fontSize: 11)),
            trailing: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: ListView(
              controller: widget.scrollController,
              children: [
                // Post content text
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    widget.post.text,
                    style: const TextStyle(fontSize: 15, height: 1.4),
                  ),
                ),

                // Post Image if available
                if (widget.post.imageUrl != null)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    height: 250,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      image: DecorationImage(
                        image: NetworkImage(widget.post.imageUrl!),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  
                const SizedBox(height: 12),
                
                // Likes/Reactions bar summary
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Row(
                    children: [
                      const Icon(Icons.favorite_rounded, color: AppTheme.errorRed, size: 20),
                      const SizedBox(width: 6),
                      Text(
                        '${widget.post.likes.length} Likes',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 16),
                const Divider(height: 1),
                
                // Comments Section Header
                const Padding(
                  padding: EdgeInsets.only(left: 16.0, top: 12.0, bottom: 8.0),
                  child: Text(
                    'Comments',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textSecondary),
                  ),
                ),

                // Comments List
                _isLoading
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : _comments.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(32.0),
                              child: Text('No comments yet.', style: TextStyle(color: AppTheme.textSecondary)),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _comments.length,
                            itemBuilder: (context, idx) {
                              final comment = _comments[idx];
                              return ListTile(
                                leading: CircleAvatar(
                                  radius: 16,
                                  backgroundImage: NetworkImage(comment.userProfilePic),
                                ),
                                title: Text(
                                  comment.userName,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                subtitle: Text(comment.text, style: const TextStyle(fontSize: 13)),
                                trailing: Text(
                                  DateFormat.jm().format(comment.createdAt),
                                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                                ),
                              );
                            },
                          ),
              ],
            ),
          ),
          
          // Comment Input Box at bottom
          const Divider(height: 1),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white12 : Colors.grey[100],
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: _commentController,
                        maxLines: null,
                        decoration: const InputDecoration(
                          hintText: 'Add a comment...',
                          border: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _isPosting ? null : _postComment,
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: AppTheme.primarySkyBlue,
                      child: _isPosting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
