import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../cubit/confessions_cubit.dart';

const _maxChars = 1000;

/// New confession (CreateConfession canvas, CF-01, CF-09).
class CreateConfessionPage extends StatelessWidget {
  const CreateConfessionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CreateConfessionCubit(context.repos.confessions),
      child: const _CreateView(),
    );
  }
}

class _CreateView extends StatefulWidget {
  const _CreateView();
  @override
  State<_CreateView> createState() => _CreateViewState();
}

class _CreateViewState extends State<_CreateView> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final body = _text.text.trim();
    if (body.isEmpty) {
      showOLSnack(context, tr('Write your confession first.'));
      return;
    }
    FocusScope.of(context).unfocus();
    final ok = await context.read<CreateConfessionCubit>().post(body);
    if (!mounted) return;
    if (ok) {
      showOLSnack(context, tr('Posted anonymously'));
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return BlocBuilder<CreateConfessionCubit, CreateConfessionState>(
      builder: (context, s) {
        final cubit = context.read<CreateConfessionCubit>();
        return Scaffold(
          appBar: OLTopBar(title: tr('New confession'), onBack: () => Navigator.pop(context)),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    OLCaution(
                      title: tr('Before you post'),
                      text: tr('Do not name real companies or people.'),
                    ),
                    const SizedBox(height: 16),
                    OLNote(
                      title: tr('Anonymous'),
                      text: tr('Your identity is kept only on the server. It is never shown to other users or stored on this post.'),
                    ),
                    const SizedBox(height: 16),
                    OLTextField(
                      label: tr('Your confession'),
                      controller: _text,
                      enabled: !s.posting,
                      minLines: 7,
                      maxLines: 12,
                      maxLength: _maxChars,
                      keyboardType: TextInputType.multiline,
                      hint: tr('What do you want to get off your chest?'),
                      onChanged: (_) => cubit.clearError(),
                    ),
                    const SizedBox(height: 6),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _text,
                      builder: (_, v, _) {
                        final n = v.text.characters.length;
                        return Semantics(
                          liveRegion: n >= _maxChars,
                          child: Text(
                            tr('{n} of {max} characters', {'n': countFormat(n), 'max': countFormat(_maxChars)}),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                                fontFamily: OLType.sans, fontSize: 16, color: n >= _maxChars ? c.danger : c.muted),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    OLSwitchRow(
                      title: tr('Save a private copy to my Activity'),
                      subtitle: tr('Only you can see it'),
                      value: s.savedToActivity,
                      onChanged: s.posting ? null : cubit.setSaved,
                    ),
                    if (s.error != null) ...[
                      const SizedBox(height: 16),
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: c.danger, width: 2),
                            borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(OLIcons.warning, color: c.danger),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(tr('Not posted'),
                                        style: TextStyle(
                                            fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.danger)),
                                    Text(s.error!,
                                        style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.text)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
                child: SafeArea(
                  top: false,
                  child: OLButton(
                    tr('Post anonymously'),
                    icon: OLIcons.confess,
                    loading: s.posting,
                    onPressed: _post,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
