import 'package:flutter/material.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../widgets/auth_widgets.dart';

class _Slide {
  final IconData icon;
  final String title;
  final String body;
  const _Slide(this.icon, this.title, this.body);
}

/// First-run slides (DB-01). Shown once, and reachable again from Settings
/// with [fromSettings] set, in which case finishing returns to Settings.
class OnboardingPage extends StatefulWidget {
  final bool fromSettings;
  const OnboardingPage({super.key, this.fromSettings = false});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pages = PageController();
  int _index = 0;
  bool _finishing = false;

  List<_Slide> get _slides => [
        _Slide(OLIcons.groups, tr('Say what you cannot say at work'),
            tr('Share a thought with your team or your class, react to posts and join the groups that matter to you.')),
        _Slide(OLIcons.confess, tr('Confess without a name'),
            tr('Post to the Confession Zone as Anonymous. Your identity stays on the server and is never shown to other users.')),
        _Slide(OLIcons.sparkle, tr('Write the hard email in seconds'),
            tr('Smart Mail turns a rough thought, even in Hinglish, into five ready-to-send emails in five tones.')),
      ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool get _isLast => _index == _slides.length - 1;

  void _next() {
    if (_isLast) {
      _finish();
    } else {
      _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await context.repos.prefs.setBool(onboardingSeenKey, true);
    if (!mounted) return;
    if (widget.fromSettings) {
      Navigator.pop(context);
      return;
    }
    switch (context.session.state.status) {
      case SessionStatus.ready:
        AppNav.toHomeReplace(context);
      case SessionStatus.needsVerification:
        AppNav.toVerifyReplace(context);
      default:
        AppNav.toLoginReplace(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final slides = _slides;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: OLGeometry.topBar,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: OLButton.quiet(tr('Skip'), onPressed: _finishing ? null : _finish),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) => _SlideView(slide: slides[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Semantics(
                    label: tr('Slide {n} of {total}', {'n': '${_index + 1}', 'total': '${slides.length}'}),
                    child: ExcludeSemantics(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < slides.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: i == _index ? 32 : 12,
                              height: 8,
                              color: i == _index ? c.strong : c.line,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  OLButton(_isLast ? tr('Get started') : tr('Next'), onPressed: _finishing ? null : _next, loading: _finishing),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  final _Slide slide;
  const _SlideView({required this.slide});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight - 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const OLHatch(height: 280, label: ''),
                    Icon(slide.icon, size: 72, color: c.head),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              OLHeading(slide.title),
              const SizedBox(height: 12),
              AuthBodyText(slide.body),
            ],
          ),
        ),
      ),
    );
  }
}
