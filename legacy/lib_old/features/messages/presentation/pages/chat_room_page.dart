import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/services/localization_service.dart';
import '../../../../core/utils/image_helper.dart';

class ChatRoomPage extends StatefulWidget {
  final String chatId;
  final String otherName;
  final String otherId;
  final String otherAvatar;

  const ChatRoomPage({
    super.key,
    required this.chatId,
    required this.otherName,
    required this.otherId,
    required this.otherAvatar,
  });

  @override
  State<ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends State<ChatRoomPage> {
  final _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _showEmojiToolbar = false;
  bool _isCompressing = false;

  final List<String> _quickEmojis = ['👍', '❤️', '😂', '😮', '😢', '🙏', '🔥', '👏'];

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendTextMessage({String? emoji}) {
    final text = _messageController.text.trim();
    if (text.isEmpty && emoji == null) return;

    FirebaseService.instance.sendMessage(
      widget.chatId,
      text,
      emoji: emoji,
    );
    _messageController.clear();
    setState(() {
      _showEmojiToolbar = false;
    });
    _scrollToBottom();
  }

  Future<void> _sendImageMessage() async {
    setState(() {
      _isCompressing = true;
    });

    try {
      final file = await ImageHelper.pickAndCompress(source: ImageSource.gallery);
      if (file != null) {
        await FirebaseService.instance.sendMessage(
          widget.chatId,
          '',
          imageFile: file,
        );
        _scrollToBottom();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to compress image: $e'), backgroundColor: AppTheme.errorRed),
      );
    } finally {
      setState(() {
        _isCompressing = false;
      });
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = FirebaseService.instance.currentUser;
    final loc = LocalizationService.instance;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundImage: NetworkImage(widget.otherAvatar),
            ),
            const SizedBox(width: 8),
            Text(widget.otherName, style: const TextStyle(fontSize: 16)),
          ],
        ),
        actions: [
          // Voice call trigger
          IconButton(
            icon: const Icon(Icons.phone_rounded),
            onPressed: () {
              Navigator.pushNamed(
                context,
                AppRoutes.call,
                arguments: {
                  'channelId': widget.chatId,
                  'callerName': widget.otherName,
                  'isVideo': false,
                },
              );
            },
          ),
          // Video call trigger
          IconButton(
            icon: const Icon(Icons.videocam_rounded),
            onPressed: () {
              Navigator.pushNamed(
                context,
                AppRoutes.call,
                arguments: {
                  'channelId': widget.chatId,
                  'callerName': widget.otherName,
                  'isVideo': true,
                },
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_isCompressing)
              const LinearProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primarySkyBlue),
              ),

            // Messages Stream List
            Expanded(
              child: StreamBuilder<List<Message>>(
                stream: FirebaseService.instance.getMessagesStream(widget.chatId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final messages = snapshot.data ?? [];
                  if (messages.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.forum_outlined, size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
                          const SizedBox(height: 16),
                          Text(
                            loc.translate('No messages yet. Say hello! 👋'),
                            style: TextStyle(color: isDark ? Colors.white60 : Colors.black54),
                          ),
                        ],
                      ),
                    );
                  }

                  // Scroll to bottom initially
                  WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, idx) {
                      final msg = messages[idx];
                      final isMe = msg.senderId == user?.uid;

                      if (msg.senderId == 'system') {
                        return const SizedBox.shrink();
                      }

                      return Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.75,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: isMe 
                                ? AppTheme.primarySkyBlue 
                                : (isDark ? theme.colorScheme.surface : Colors.grey[100]),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(isMe ? 16 : 0),
                              bottomRight: Radius.circular(isMe ? 0 : 16),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Image
                              if (msg.imageUrl != null) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    msg.imageUrl!,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(height: 4),
                              ],

                              // Text
                              if (msg.text.isNotEmpty && msg.emoji == null)
                                Text(
                                  msg.text,
                                  style: TextStyle(
                                    color: isMe ? Colors.white : (isDark ? Colors.white70 : Colors.black),
                                    fontSize: 14,
                                  ),
                                ),

                              // Emoji reaction
                              if (msg.emoji != null)
                                Text(
                                  msg.emoji!,
                                  style: const TextStyle(fontSize: 32),
                                ),

                              const SizedBox(height: 4),

                              // Status seen ticks & Timestamp
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    "${msg.timestamp.hour}:${msg.timestamp.minute.toString().padLeft(2, '0')}",
                                    style: TextStyle(
                                      color: isMe ? Colors.white60 : (isDark ? Colors.white54 : Colors.black45),
                                      fontSize: 9,
                                    ),
                                  ),
                                  if (isMe) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.done_all_rounded,
                                      size: 14,
                                      color: msg.isSeen ? Colors.white : Colors.white60,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            // Emoji quick bar drawer
            if (_showEmojiToolbar)
              Container(
                color: isDark ? theme.colorScheme.surface : Colors.grey[100],
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _quickEmojis.map((emoji) {
                    return GestureDetector(
                      onTap: () => _sendTextMessage(emoji: emoji),
                      child: Text(emoji, style: const TextStyle(fontSize: 28)),
                    );
                  }).toList(),
                ),
              ),

            // Text entry row
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? theme.colorScheme.surface : Colors.white,
                border: Border(
                  top: BorderSide(color: isDark ? Colors.white12 : Colors.grey[200]!),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      _showEmojiToolbar ? Icons.keyboard_rounded : Icons.emoji_emotions_outlined,
                      color: isDark ? Colors.white70 : AppTheme.textSecondary,
                    ),
                    onPressed: () {
                      setState(() {
                        _showEmojiToolbar = !_showEmojiToolbar;
                      });
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.image_outlined, color: isDark ? Colors.white70 : AppTheme.textSecondary),
                    onPressed: _sendImageMessage,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: loc.translate("Type a message..."),
                        filled: false,
                        border: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onSubmitted: (_) => _sendTextMessage(),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send_rounded, color: AppTheme.primarySkyBlue),
                    onPressed: () => _sendTextMessage(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
