import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/create_post_cubit.dart';

/// New post with text and one photo or one video (FD-03, FD-04).
/// Pops with the created [Post] on success.
class CreatePostPage extends StatelessWidget {
  /// 'image' or 'video' to open the matching picker straight away.
  final String? startWithMedia;
  const CreatePostPage({super.key, this.startWithMedia});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => CreatePostCubit(feed: ctx.repos.feed, media: ctx.repos.media),
      child: _CreatePostView(startWithMedia: startWithMedia),
    );
  }
}

class _CreatePostView extends StatefulWidget {
  final String? startWithMedia;
  const _CreatePostView({this.startWithMedia});

  @override
  State<_CreatePostView> createState() => _CreatePostViewState();
}

class _CreatePostViewState extends State<_CreatePostView> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    final start = widget.startWithMedia;
    if (start == 'image' || start == 'video') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pick(start == 'video' ? MediaType.video : MediaType.image);
      });
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick(MediaType type) async {
    try {
      await context.read<CreatePostCubit>().pick(type);
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  Future<void> _publish() async {
    FocusScope.of(context).unfocus();
    try {
      final post = await context.read<CreatePostCubit>().publish();
      if (!mounted) return;
      showOLSnack(context, tr('Your post is live'));
      Navigator.pop(context, post);
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  Future<void> _leave() async {
    final s = context.read<CreatePostCubit>().state;
    if (s.publishing) return;
    if (s.text.trim().isNotEmpty || s.media != null) {
      final ok = await confirmOL(
        context,
        title: tr('Discard post?'),
        message: tr('Your text and attachment will not be saved.'),
        confirmLabel: tr('Discard'),
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final s = context.watch<CreatePostCubit>().state;
    final cubit = context.read<CreatePostCubit>();
    final me = context.watch<SessionCubit>().state.profile;

    return PopScope(
      canPop: !s.publishing && s.text.trim().isEmpty && s.media == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leadingWidth: 96,
          leading: Padding(
            padding: const EdgeInsets.only(left: 4),
            child: OLButton.quiet(tr('Cancel'), onPressed: s.publishing ? null : _leave),
          ),
          centerTitle: true,
          title: Text(
            tr('New post'),
            style: TextStyle(fontSize: OLType.h3, color: c.head),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OLButton(tr('Post'), expand: false, loading: s.publishing, onPressed: s.canPost ? _publish : null),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  OLAvatar(name: me?.name ?? '', url: me?.profilePicUrl),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          me?.name ?? '',
                          style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text),
                        ),
                        Text(
                          tr('Posting to Home'),
                          style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Semantics(
                label: tr('Post text'),
                child: TextField(
                  controller: _text,
                  readOnly: s.publishing,
                  minLines: 6,
                  maxLines: 12,
                  maxLength: 2000,
                  autofocus: widget.startWithMedia == null,
                  onChanged: cubit.setText,
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.text),
                  decoration: InputDecoration(
                    hintText: tr('What is on your mind?'),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
                      borderSide: BorderSide(color: c.line),
                    ),
                  ),
                ),
              ),
              if (s.media != null) ...[
                const SizedBox(height: 16),
                _MediaPreview(state: s, onRemove: s.publishing ? null : cubit.removeMedia),
              ],
              if (s.picking) ...[const SizedBox(height: 16), const LinearProgressIndicator()],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OLButton.outline(
                      tr('Add photo'),
                      icon: OLIcons.photo,
                      onPressed: s.publishing || s.picking ? null : () => _pick(MediaType.image),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OLButton.outline(
                      tr('Add video'),
                      icon: OLIcons.video,
                      onPressed: s.publishing || s.picking ? null : () => _pick(MediaType.video),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                tr('One photo or one video per post. Photos up to 10 MB, videos up to 100 MB.'),
                style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.muted),
              ),
              if (s.publishing) ...[
                const SizedBox(height: 16),
                _UploadProgress(progress: s.progress, hasMedia: s.media != null, onCancel: cubit.cancelUpload),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MediaPreview extends StatelessWidget {
  final CreatePostState state;
  final VoidCallback? onRemove;
  const _MediaPreview({required this.state, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final isVideo = state.mediaType == MediaType.video;
    final bytes = state.previewBytes;
    final Widget preview = !isVideo && bytes != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(OLGeometry.cardRadius),
            child: Semantics(
              image: true,
              label: tr('Selected photo'),
              child: Image.memory(bytes, height: 180, width: double.infinity, fit: BoxFit.cover),
            ),
          )
        : OLHatch(height: 180, label: isVideo ? tr('Selected video: {name}', {'name': state.media!.name}) : tr('Selected photo'));
    return Stack(
      children: [
        preview,
        Positioned(
          top: 4,
          right: 4,
          child: Material(
            color: c.surface,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: c.line),
              borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
            ),
            child: IconButton(
              icon: Icon(OLIcons.close, size: 20, color: c.text),
              tooltip: isVideo ? tr('Remove video') : tr('Remove photo'),
              onPressed: onRemove,
            ),
          ),
        ),
      ],
    );
  }
}

class _UploadProgress extends StatelessWidget {
  final double progress;
  final bool hasMedia;
  final VoidCallback onCancel;
  const _UploadProgress({required this.progress, required this.hasMedia, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final pct = (progress * 100).round();
    return OLCard(
      tint: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            hasMedia ? tr('Uploading {n}%', {'n': '$pct'}) : tr('Publishing'),
            style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: tr('Upload progress'),
            value: '$pct%',
            child: hasMedia ? OLBar(value: progress) : const LinearProgressIndicator(),
          ),
          if (hasMedia) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OLButton.quiet(tr('Cancel upload'), icon: OLIcons.close, onPressed: onCancel),
            ),
          ],
        ],
      ),
    );
  }
}
