import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/mail_templates.dart';
import '../../../data/models/models.dart';
import '../cubit/mail_cubit.dart';
import '../widgets/email_card.dart';

/// Smart Mail tab body (PRD 6.5). Shown under the shell's top bar, so it has
/// no AppBar of its own.
class MailTab extends StatelessWidget {
  const MailTab({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.repos.mail;
    final uid = context.uid;
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => MailCubit(repo, uid)),
        BlocProvider(create: (_) => DraftsCubit(repo, uid)),
      ],
      child: const _MailView(),
    );
  }
}

class _MailView extends StatefulWidget {
  const _MailView();
  @override
  State<_MailView> createState() => _MailViewState();
}

class _MailViewState extends State<_MailView> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final _rough = TextEditingController();
  final _recipient = TextEditingController();

  @override
  void dispose() {
    _tabs.dispose();
    _rough.dispose();
    _recipient.dispose();
    super.dispose();
  }

  void _editDraft(MailDraft d) {
    final cubit = context.read<MailCubit>();
    if (cubit.state.busy) {
      showOLSnack(context, tr('Please wait for the current emails to finish generating.'));
      return;
    }
    _rough.text = d.originalText;
    cubit.loadDraft(d);
    _tabs.animateTo(0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            tabs: [
              Tab(height: 48, text: tr('Write')),
              Tab(height: 48, text: tr('Saved drafts')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _WriteView(rough: _rough, recipient: _recipient),
                _DraftsView(onEdit: _editDraft, onWrite: () => _tabs.animateTo(0)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _copy(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  showOLSnack(context, tr('Email copied to clipboard'));
}

/// Fixed action area above the tab bar with a hairline top border.
class _BottomBar extends StatelessWidget {
  final Widget child;
  const _BottomBar({required this.child});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: context.ol.line))),
      child: SafeArea(top: false, child: child),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, height: 1.3, color: context.ol.text));
}

// ---------------------------------------------------------------------------
// Write
// ---------------------------------------------------------------------------

class _WriteView extends StatelessWidget {
  final TextEditingController rough;
  final TextEditingController recipient;
  const _WriteView({required this.rough, required this.recipient});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MailCubit, MailState>(
      buildWhen: (a, b) => a.hasResults != b.hasResults,
      builder: (context, s) => s.hasResults ? const _ResultsView() : _FormView(rough: rough, recipient: recipient),
    );
  }
}

class _FormView extends StatelessWidget {
  final TextEditingController rough;
  final TextEditingController recipient;
  const _FormView({required this.rough, required this.recipient});

  Future<void> _generate(BuildContext context) async {
    final cubit = context.read<MailCubit>();
    final text = rough.text.trim();
    if (text.isEmpty) {
      showOLSnack(context, tr('Type a few words about the email first.'));
      return;
    }
    if (cubit.state.greeting == MailGreeting.firstName && recipient.text.trim().isEmpty) {
      showOLSnack(context, tr("Enter the recipient's first name, or choose Dear Sir or Madam."));
      return;
    }
    FocusScope.of(context).unfocus();
    try {
      await cubit.generate(rawText: text, recipientName: recipient.text.trim(), senderName: context.me?.name ?? '');
    } catch (e) {
      if (!context.mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MailCubit, MailState>(
      builder: (context, s) {
        final cubit = context.read<MailCubit>();
        final correct = s.mode == MailMode.correct;
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  OLSegmented<String>(
                    options: [
                      (MailMode.generate, tr('Generate from scratch')),
                      (MailMode.correct, tr('Correct and improve draft')),
                    ],
                    value: s.mode,
                    onChanged: s.generating ? (_) {} : cubit.setMode,
                  ),
                  const SizedBox(height: 16),
                  OLTextField(
                    label: correct ? tr('Your draft') : tr('Your rough thought'),
                    controller: rough,
                    enabled: !s.generating,
                    minLines: 5,
                    maxLines: 10,
                    keyboardType: TextInputType.multiline,
                    hint: correct
                        ? tr('Paste the email you want corrected and improved')
                        : tr('For example: Boss ko bolna hai ki kal bimar hu, chutti chahiye'),
                    helper: tr('English or Hinglish both work.'),
                  ),
                  const SizedBox(height: 16),
                  _Label(tr('Output length')),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final l in mailLengths)
                        OLChip(
                          label: tr(l),
                          selected: s.length == l,
                          onTap: s.generating ? null : () => cubit.setLength(l),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Label(tr('Greeting')),
                  const SizedBox(height: 6),
                  OLSegmented<String>(
                    options: [
                      (MailGreeting.formal, tr('Dear Sir or Madam')),
                      (MailGreeting.firstName, tr('First name')),
                    ],
                    value: s.greeting,
                    onChanged: s.generating ? (_) {} : cubit.setGreeting,
                  ),
                  if (s.greeting == MailGreeting.firstName) ...[
                    const SizedBox(height: 16),
                    OLTextField(
                      label: tr('Recipient first name'),
                      controller: recipient,
                      enabled: !s.generating,
                      hint: tr('For example: Priya'),
                      textInputAction: TextInputAction.done,
                    ),
                  ],
                  const SizedBox(height: 16),
                  OLNote(title: tr('Note'), text: tr('Your emails are signed with your own name.')),
                ],
              ),
            ),
            _BottomBar(
              child: OLButton(
                tr('Generate five emails'),
                icon: OLIcons.sparkle,
                loading: s.generating,
                onPressed: () => _generate(context),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ResultsView extends StatelessWidget {
  const _ResultsView();

  Future<void> _save(BuildContext context, int index, String text) async {
    if (text.trim().isEmpty) {
      showOLSnack(context, tr('The email is empty.'));
      return;
    }
    try {
      final updated = await context.read<MailCubit>().saveDraft(index, text);
      if (!context.mounted) return;
      showOLSnack(context, updated ? tr('Draft updated') : tr('Draft saved'));
    } catch (e) {
      if (!context.mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  Future<void> _more(BuildContext context) async {
    try {
      await context.read<MailCubit>().generateMore(senderName: context.me?.name ?? '');
    } catch (e) {
      if (!context.mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MailCubit, MailState>(
      builder: (context, s) {
        final cubit = context.read<MailCubit>();
        final editing = s.editingDraftId != null;
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(tr('Detected'), style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: context.ol.muted)),
                            OLTag(tr(mailCategoryLabels[s.category] ?? mailCategoryLabels['general']!), gold: true),
                          ],
                        ),
                      ),
                      OLButton.quiet(tr('Change input'), icon: OLIcons.edit, onPressed: s.busy ? null : cubit.clearResults),
                    ],
                  ),
                  if (s.fromFallback) ...[
                    const SizedBox(height: 12),
                    OLNote(
                      title: tr('Simplified template'),
                      text: tr('AI generation was unavailable, so these are basic templates rather than AI-written emails. '
                          'Please review them before sending.'),
                    ),
                  ],
                  if (editing) ...[
                    const SizedBox(height: 12),
                    OLNote(
                      title: tr('Editing a saved draft'),
                      text: tr('Change the text below and save to update this draft.'),
                    ),
                  ],
                  for (var i = 0; i < s.emails.length; i++) ...[
                    const SizedBox(height: 12),
                    EmailCard(
                      key: ObjectKey(s.emails[i]),
                      email: s.emails[i],
                      initiallyExpanded: i == 0,
                      editable: editing && i == 0,
                      saved: s.savedIds.containsKey(i),
                      saving: s.saving.contains(i),
                      onCopy: (t) => _copy(context, t),
                      onSave: (t) => _save(context, i, t),
                    ),
                  ],
                ],
              ),
            ),
            _BottomBar(
              child: OLButton.outline(
                tr('Generate more tones'),
                loading: s.loadingMore,
                onPressed: s.busy ? null : () => _more(context),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Saved drafts (SM-08)
// ---------------------------------------------------------------------------

class _DraftsView extends StatelessWidget {
  final ValueChanged<MailDraft> onEdit;
  final VoidCallback onWrite;
  const _DraftsView({required this.onEdit, required this.onWrite});

  Future<void> _delete(BuildContext context, MailDraft d) async {
    final ok = await confirmOL(
      context,
      title: tr('Delete this draft?'),
      message: tr('The draft will be removed from your saved drafts. This cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final mail = context.read<MailCubit>();
    try {
      await context.read<DraftsCubit>().delete(d.id);
      if (mail.state.editingDraftId == d.id) mail.clearResults();
      if (!context.mounted) return;
      showOLSnack(context, tr('Draft deleted'));
    } catch (e) {
      if (!context.mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DraftsCubit, DraftsState>(
      builder: (context, s) {
        if (s.loading) return const OLLoadingList(itemHeight: 160);
        if (s.error != null) return OLErrorView(message: s.error!, onRetry: context.read<DraftsCubit>().retry);
        if (s.drafts.isEmpty) {
          return OLEmptyState(
            icon: OLIcons.save,
            title: tr('No saved drafts'),
            message: tr('Emails you save from Smart Mail appear here.'),
            actionLabel: tr('Write an email'),
            onAction: onWrite,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: s.drafts.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final d = s.drafts[i];
            return _DraftCard(
              draft: d,
              deleting: s.deleting.contains(d.id),
              onCopy: () => _copy(context, d.refinedText),
              onEdit: () => onEdit(d),
              onDelete: () => _delete(context, d),
            );
          },
        );
      },
    );
  }
}

class _DraftCard extends StatelessWidget {
  final MailDraft draft;
  final bool deleting;
  final VoidCallback onCopy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _DraftCard({required this.draft, required this.deleting, required this.onCopy, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final preview = draft.refinedText.replaceAll(RegExp(r'\s+'), ' ').trim();
    return OLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(child: OLTag(draft.tone.isEmpty ? tr('Draft') : draft.tone)),
              const Spacer(),
              const SizedBox(width: 8),
              Text(shortDate(draft.updatedAt), style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted)),
            ],
          ),
          const SizedBox(height: 12),
          Text(preview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.muted)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: OLButton.outline(tr('Copy'), icon: OLIcons.copy, onPressed: onCopy)),
              const SizedBox(width: 8),
              Expanded(child: OLButton.outline(tr('Edit'), icon: OLIcons.edit, onPressed: deleting ? null : onEdit)),
              const SizedBox(width: 8),
              SizedBox(
                width: OLGeometry.touch,
                height: OLGeometry.touch,
                child: deleting
                    ? Center(
                        child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: c.head)))
                    : IconButton(
                        tooltip: tr('Delete draft'),
                        onPressed: onDelete,
                        style: IconButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(OLGeometry.controlRadius), side: BorderSide(color: c.line)),
                        ),
                        icon: Icon(OLIcons.delete, color: c.text),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
