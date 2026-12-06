import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/chat_room_cubit.dart';
import '../widgets/message_bubble.dart';

/// One to one chat (MS-04 to MS-07) with call buttons (CL-02, CL-06).
class ChatRoomPage extends StatelessWidget {
  final String chatId;
  final String otherUid;
  const ChatRoomPage({super.key, required this.chatId, required this.otherUid});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => ChatRoomCubit(
        chat: ctx.repos.chat,
        profiles: ctx.repos.profiles,
        media: ctx.repos.media,
        calls: ctx.repos.calls,
        chatId: chatId,
        otherUid: otherUid,
        me: ctx.uid,
      ),
      child: _ChatRoomView(chatId: chatId, otherUid: otherUid),
    );
  }
}

class _ChatRoomView extends StatefulWidget {
  final String chatId;
  final String otherUid;
  const _ChatRoomView({required this.chatId, required this.otherUid});

  @override
  State<_ChatRoomView> createState() => _ChatRoomViewState();
}

class _ChatRoomViewState extends State<_ChatRoomView> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      final has = _text.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final text = _text.text;
    if (text.trim().isEmpty) return;
    _text.clear();
    _toBottom();
    final err = await context.read<ChatRoomCubit>().sendText(text);
    if (err != null && mounted) showOLSnack(context, err);
  }

  Future<void> _sendImage() async {
    final cubit = context.read<ChatRoomCubit>();
    final future = cubit.pickAndSendImage();
    _toBottom();
    final err = await future;
    if (err != null && mounted) showOLSnack(context, err);
  }

  Future<void> _retry(String localId) async {
    final err = await context.read<ChatRoomCubit>().retry(localId);
    if (err != null && mounted) showOLSnack(context, err);
  }

  Future<void> _call(bool video) async {
    final me = context.me;
    if (me == null) return;
    try {
      final call = await context.read<ChatRoomCubit>().startCall(me, isVideo: video);
      if (!mounted) return;
      AppNav.toCall(context, call.id);
    } catch (e) {
      if (!mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final st = context.watch<ChatRoomCubit>().state;
    // CL-06: calls only while still friends.
    final isFriend = context.select<SessionCubit, bool>((s) => s.state.user?.friends.contains(widget.otherUid) ?? false);
    final other = st.other;
    final name = other?.name ?? '';
    final online = isOnline(other?.lastSeen);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: OLGeometry.topBar,
        titleSpacing: 0,
        leading: IconButton(icon: const Icon(OLIcons.back), tooltip: tr('Back'), onPressed: () => Navigator.pop(context)),
        title: Semantics(
          button: true,
          label: tr('Open profile of {name}', {'name': name}),
          excludeSemantics: true,
          child: InkWell(
            onTap: () => AppNav.toUser(context, widget.otherUid),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: OLGeometry.touch),
              child: Row(
                children: [
                  OLAvatar.small(name: name.isEmpty ? '?' : name, url: other?.profilePicUrl, online: online),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontFamily: OLType.sans,
                                fontWeight: FontWeight.w600,
                                fontSize: OLType.body,
                                height: 1.2,
                                color: c.text)),
                        if (other != null)
                          Text(presenceText(other.lastSeen),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: OLType.sans, fontSize: OLType.body, height: 1.2, color: c.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          if (isFriend && st.startingCall)
            const SizedBox(
              width: OLGeometry.touch * 2,
              height: OLGeometry.touch,
              child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            )
          else if (isFriend) ...[
            IconButton(icon: const Icon(OLIcons.phone), tooltip: tr('Voice call'), onPressed: () => _call(false)),
            IconButton(icon: const Icon(OLIcons.videoCall), tooltip: tr('Video call'), onPressed: () => _call(true)),
          ],
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: c.line),
        ),
      ),
      body: BlocListener<ChatRoomCubit, ChatRoomState>(
        // Keep the newest message in view when messages arrive or are sent.
        listenWhen: (a, b) =>
            b.messages.length != a.messages.length || b.outgoing.length > a.outgoing.length,
        listener: (_, _) => _toBottom(),
        child: Column(
          children: [
            Expanded(child: _messagesArea(context, st)),
            _composer(context, st),
          ],
        ),
      ),
    );
  }

  Widget _messagesArea(BuildContext context, ChatRoomState st) {
    final cubit = context.read<ChatRoomCubit>();
    switch (st.status) {
      case ChatRoomStatus.loading:
        return const OLLoadingList(itemHeight: 56);
      case ChatRoomStatus.error:
        return OLErrorView(message: st.error ?? tr('Messages could not be loaded.'), onRetry: cubit.retryLoad);
      case ChatRoomStatus.ready:
        break;
    }
    final messages = cubit.visibleMessages;
    if (messages.isEmpty) {
      return OLEmptyState(
        icon: OLIcons.chats,
        title: tr('No messages yet'),
        message: tr('Say hello to start the conversation.'),
        actionLabel: tr('Write a message'),
        onAction: () => _focus.requestFocus(),
      );
    }
    final items = _buildItems(context, messages, cubit.me);
    // Reversed so the newest message sits at the bottom and new messages
    // stay in view without manual scrolling.
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (_, i) => items[items.length - 1 - i],
    );
  }

  List<Widget> _buildItems(BuildContext context, List<ChatMessage> messages, String me) {
    final c = context.ol;
    final out = <Widget>[];
    DateTime? lastDay;
    var lastMine = -1;
    for (var i = messages.length - 1; i >= 0; i--) {
      final m = messages[i];
      if (m.senderId == me && m.type != MessageType.system && m.type != MessageType.call) {
        lastMine = i;
        break;
      }
    }
    for (var i = 0; i < messages.length; i++) {
      final m = messages[i];
      final t = m.createdAt;
      if (t != null) {
        final day = DateTime(t.year, t.month, t.day);
        if (lastDay == null || day != lastDay) {
          lastDay = day;
          out.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_dayLabel(day),
                textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: OLType.body)),
          ));
        }
      }
      final mine = m.senderId == me;
      final gap = i == 0 ? 0.0 : 10.0;
      final retry = m.sendState == SendState.failed ? () => _retry(m.id) : null;
      final outgoing = context.read<ChatRoomCubit>().outgoingFor(m.id);
      out.add(Padding(
        padding: EdgeInsets.only(top: gap),
        child: MessageBubble(message: m, mine: mine, progress: outgoing?.progress, onRetry: retry),
      ));
      if (mine && (i == lastMine || m.sendState == SendState.failed)) {
        out.add(MessageStatusLine(message: m, onRetry: retry));
      }
    }
    return out;
  }

  String _dayLabel(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return tr('Today');
    if (diff == 1) return tr('Yesterday');
    return shortDate(day);
  }

  Widget _composer(BuildContext context, ChatRoomState st) {
    final c = context.ol;
    final uploading = st.outgoing.any((o) => o.type == MessageType.image && o.sendState == SendState.pending);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              icon: const Icon(OLIcons.photo),
              tooltip: tr('Send image'),
              onPressed: uploading ? null : _sendImage,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: TextField(
                controller: _text,
                focusNode: _focus,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: TextStyle(fontFamily: OLType.sans, fontSize: OLType.body, color: c.text),
                decoration: InputDecoration(
                  hintText: tr('Message'),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(OLIcons.send),
              tooltip: tr('Send'),
              onPressed: _hasText ? _send : null,
            ),
          ],
        ),
      ),
    );
  }
}
