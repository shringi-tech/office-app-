import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/create_announcement_cubit.dart';
import '../widgets/group_widgets.dart';

/// New announcement with optional photo or video (GR-05).
class CreateAnnouncementPage extends StatelessWidget {
  final String groupId;
  const CreateAnnouncementPage({super.key, required this.groupId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) =>
          CreateAnnouncementCubit(groups: ctx.repos.groups, mediaRepo: ctx.repos.media, groupId: groupId),
      child: const _CreateAnnouncementView(),
    );
  }
}

class _CreateAnnouncementView extends StatefulWidget {
  const _CreateAnnouncementView();
  @override
  State<_CreateAnnouncementView> createState() => _CreateAnnouncementViewState();
}

class _CreateAnnouncementViewState extends State<_CreateAnnouncementView> {
  final _title = TextEditingController();
  final _content = TextEditingController();

  @override
  void initState() {
    super.initState();
    _title.addListener(_changed);
    _content.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  bool get _valid => _title.text.trim().isNotEmpty && _content.text.trim().isNotEmpty;

  Future<void> _pick(MediaType type) async {
    try {
      await context.read<CreateAnnouncementCubit>().pick(type);
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  Future<void> _submit() async {
    if (!_valid) return;
    FocusScope.of(context).unfocus();
    try {
      await context.read<CreateAnnouncementCubit>().submit(title: _title.text, content: _content.text);
      if (!mounted) return;
      showOLSnack(context, tr('Announcement published'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  Widget _attachment(CreateAnnouncementState s, bool locked) {
    final c = context.ol;
    final cubit = context.read<CreateAnnouncementCubit>();
    if (s.media == null) {
      return Row(
        children: [
          Expanded(
            child: OLButton.outline(tr('Add photo'),
                icon: OLIcons.photo, onPressed: locked || s.picking ? null : () => _pick(MediaType.image)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OLButton.outline(tr('Add video'),
                icon: OLIcons.video, onPressed: locked || s.picking ? null : () => _pick(MediaType.video)),
          ),
        ],
      );
    }
    final isVideo = s.mediaType == MediaType.video;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isVideo ? tr('Video') : tr('Photo'), style: strongStyle(context)),
        const SizedBox(height: 6),
        if (!isVideo && s.imageBytes != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.memory(s.imageBytes!,
                height: 200, width: double.infinity, fit: BoxFit.cover, semanticLabel: tr('Attached photo')),
          )
        else
          OLCard(
            tint: true,
            child: Row(
              children: [
                Icon(isVideo ? OLIcons.video : OLIcons.photo, color: c.head),
                const SizedBox(width: 12),
                Expanded(child: Text(s.media!.name, style: strongStyle(context), overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
        const SizedBox(height: 8),
        OLButton.quiet(isVideo ? tr('Remove video') : tr('Remove photo'),
            icon: OLIcons.delete, onPressed: locked ? null : cubit.removeMedia),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CreateAnnouncementCubit>().state;
    final locked = s.submitting;
    final progress = s.progress;
    return PopScope(
      canPop: !locked,
      child: Scaffold(
        appBar: OLTopBar(
          title: tr('New announcement'),
          onBack: locked ? null : () => Navigator.pop(context),
          actions: [
            OLButton(tr('Publish'), expand: false, loading: locked, onPressed: _valid ? _submit : null),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            OLTextField(
              label: tr('Title'),
              controller: _title,
              hint: tr('For example, Design review on Thursday'),
              maxLength: 120,
              enabled: !locked,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            OLTextField(
              label: tr('Message'),
              controller: _content,
              hint: tr('What does the group need to know?'),
              maxLength: 2000,
              maxLines: 8,
              minLines: 4,
              enabled: !locked,
              keyboardType: TextInputType.multiline,
            ),
            const SizedBox(height: 16),
            _attachment(s, locked),
            if (s.picking) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(minHeight: 2),
            ],
            if (locked && progress != null) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(tr('Uploading {percent}%', {'percent': '${(progress * 100).round()}'}),
                    style: strongStyle(context)),
              ),
              const SizedBox(height: 6),
              OLBar(value: progress),
            ],
            const SizedBox(height: 16),
            Text(tr('Photos up to 10 MB and videos up to 100 MB. Every member is notified.'), style: mutedStyle(context)),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
