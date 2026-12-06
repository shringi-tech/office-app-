import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/create_poll_cubit.dart';
import '../widgets/group_widgets.dart';

/// New poll: question, category, two to five options, optional cover image
/// (GR-06, GR-09).
class CreatePollPage extends StatelessWidget {
  final String groupId;
  const CreatePollPage({super.key, required this.groupId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => CreatePollCubit(groups: ctx.repos.groups, media: ctx.repos.media, groupId: groupId),
      child: const _CreatePollView(),
    );
  }
}

class _CreatePollView extends StatefulWidget {
  const _CreatePollView();
  @override
  State<_CreatePollView> createState() => _CreatePollViewState();
}

class _CreatePollViewState extends State<_CreatePollView> {
  static const _min = 2;
  static const _max = 5;

  final _question = TextEditingController();
  final List<TextEditingController> _options = [];

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < _min; i++) {
      _options.add(_newOption());
    }
    _question.addListener(_changed);
  }

  TextEditingController _newOption() => TextEditingController()..addListener(_changed);

  void _changed() {
    if (mounted) setState(() {});
  }

  void _addOption() {
    if (_options.length >= _max) return;
    setState(() => _options.add(_newOption()));
  }

  /// Removes an option field and disposes its controller (GR-09).
  void _removeOption(TextEditingController c) {
    if (_options.length <= _min) return;
    setState(() => _options.remove(c));
    c.removeListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
  }

  @override
  void dispose() {
    _question.dispose();
    for (final c in _options) {
      c.dispose();
    }
    _options.clear();
    super.dispose();
  }

  bool get _valid {
    if (_question.text.trim().isEmpty) return false;
    final opts = [for (final c in _options) c.text.trim().toLowerCase()];
    if (opts.length < _min || opts.length > _max || opts.any((o) => o.isEmpty)) return false;
    return opts.toSet().length == opts.length;
  }

  bool get _hasDuplicate {
    final opts = [for (final c in _options) c.text.trim().toLowerCase()].where((o) => o.isNotEmpty).toList();
    return opts.toSet().length != opts.length;
  }

  Future<void> _pickImage() async {
    try {
      await context.read<CreatePollCubit>().pickImage();
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  Future<void> _submit() async {
    if (!_valid) return;
    FocusScope.of(context).unfocus();
    try {
      await context.read<CreatePollCubit>().submit(
            question: _question.text,
            options: [for (final c in _options) c.text],
          );
      if (!mounted) return;
      showOLSnack(context, tr('Poll published'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final s = context.watch<CreatePollCubit>().state;
    final cubit = context.read<CreatePollCubit>();
    final locked = s.submitting;
    return PopScope(
      canPop: !locked,
      child: Scaffold(
        appBar: OLTopBar(
          title: tr('New poll'),
          onBack: locked ? null : () => Navigator.pop(context),
          actions: [
            OLButton(tr('Publish'), expand: false, loading: locked, onPressed: _valid ? _submit : null),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            OLTextField(
              label: tr('Question'),
              controller: _question,
              hint: tr('What do you want to ask?'),
              maxLength: 200,
              maxLines: 3,
              minLines: 1,
              enabled: !locked,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            Text(tr('Category'), style: strongStyle(context)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in pollCategories.entries)
                  OLChip(
                    label: tr(e.value),
                    selected: s.category == e.key,
                    onTap: locked ? null : () => cubit.setCategory(e.key),
                  ),
              ],
            ),
            if (s.anonymous) ...[
              const SizedBox(height: 12),
              OLNote(title: tr('Anonymous'), text: tr('Votes in this category never show who voted.')),
            ],
            const SizedBox(height: 16),
            Text(tr('Options (2 to 5)'), style: strongStyle(context)),
            const SizedBox(height: 6),
            for (var i = 0; i < _options.length; i++)
              Padding(
                key: ObjectKey(_options[i]),
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: OLTextField(
                        label: tr('Option {n}', {'n': '${i + 1}'}),
                        controller: _options[i],
                        maxLength: 80,
                        enabled: !locked,
                        textInputAction: TextInputAction.next,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: IconButton(
                        icon: const Icon(OLIcons.close),
                        tooltip: tr('Remove option {n}', {'n': '${i + 1}'}),
                        onPressed: locked || _options.length <= _min ? null : () => _removeOption(_options[i]),
                      ),
                    ),
                  ],
                ),
              ),
            if (_hasDuplicate) ...[
              Text(tr('Each option must be different.'), style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.danger)),
              const SizedBox(height: 12),
            ],
            if (_options.length < _max)
              OLButton.outline(tr('Add option'), icon: OLIcons.add, onPressed: locked ? null : _addOption),
            const SizedBox(height: 16),
            if (s.imageBytes != null) ...[
              Text(tr('Cover image'), style: strongStyle(context)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.memory(s.imageBytes!,
                    height: 180, width: double.infinity, fit: BoxFit.cover, semanticLabel: tr('Cover image')),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OLButton.quiet(tr('Remove image'),
                    icon: OLIcons.delete, onPressed: locked ? null : cubit.removeImage),
              ),
            ] else
              OLButton.outline(tr('Add cover image'),
                  icon: OLIcons.photo, loading: s.picking, onPressed: locked ? null : _pickImage),
            const SizedBox(height: 16),
            Text(tr('Each member can vote once. Anonymous categories never show who voted.'), style: mutedStyle(context)),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
