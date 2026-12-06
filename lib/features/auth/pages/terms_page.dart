import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../widgets/auth_widgets.dart';

/// Terms of Use and Privacy Notice shown at registration (NF-04).
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  List<(String, List<String>)> get _sections => [
        (
          tr('About these terms'),
          [
            tr('These Terms of Use and this Privacy Notice apply to everyone who uses Office Lafada. By creating an account you agree to them. If you do not agree, please do not use the app.'),
          ],
        ),
        (
          tr('Who can use Office Lafada'),
          [
            tr('You must be at least 13 years old to create an account. We ask for your age at registration and do not knowingly allow anyone younger to use the app.'),
            tr('You are responsible for keeping your password private and for everything that happens under your account.'),
          ],
        ),
        (
          tr('Anonymous confessions'),
          [
            tr('Posts in the Confession Zone are shown to other users as Anonymous. Your name, username and avatar are never shown with a confession.'),
            tr('To keep the community safe, the link between a confession and its author is stored securely on our servers. It is used only to enforce these terms, for example to act on reports of harmful content, and where the law requires it.'),
          ],
        ),
        (
          tr('Content rules'),
          [
            tr('Do not post content that harasses, threatens, or discriminates against any person or group, that reveals someone else\'s personal information, or that is unlawful, sexually explicit, or violent.'),
            tr('Do not name or identify colleagues, classmates, teachers or managers in a way that could harm them, including in anonymous posts.'),
            tr('Do not impersonate others, send spam, or try to interfere with the app or other users\' accounts.'),
            tr('We may remove content or suspend accounts that break these rules.'),
          ],
        ),
        (
          tr('Reporting and blocking'),
          [
            tr('You can report any post, comment, confession, message or profile from its menu. Reports are reviewed and the person you report is not told who reported them.'),
            tr('You can block any user. Blocked users cannot message you, and their posts are hidden from you.'),
          ],
        ),
        (
          tr('What we collect'),
          [
            tr('We collect only what the app needs to work: your name, username, email address, age, role, organisation and avatar, the content you post, and basic technical data such as when you were last active and the device token used for notifications.'),
            tr('We use this data to run the app, keep it secure, and send you the notifications you choose. We do not sell your personal data.'),
          ],
        ),
        (
          tr('Your choices and deleting your account'),
          [
            tr('You can edit your profile, change your notification settings and block other users at any time.'),
            tr('You can delete your account from Settings. When you do, your account is closed straight away and your personal data, posts, comments, messages and connections are removed within thirty days.'),
          ],
        ),
        (
          tr('Changes to these terms'),
          [
            tr('We may update these terms from time to time. When we make a significant change, we will tell you in the app before it takes effect.'),
          ],
        ),
        (
          tr('Contact'),
          [
            tr('If you have a question about these terms or your data, contact us through the app.'),
          ],
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final sections = _sections;
    return Scaffold(
      appBar: OLTopBar(title: tr('Terms and privacy'), onBack: () => Navigator.pop(context)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          children: [
            OLHeading(tr('Terms of Use and Privacy Notice')),
            const SizedBox(height: 8),
            AuthBodyText(tr('Please read these terms carefully. They explain how Office Lafada works and how we look after your data.')),
            for (final (title, paras) in sections) ...[
              const SizedBox(height: 24),
              OLSectionTitle(title),
              for (final p in paras) ...[
                const SizedBox(height: 8),
                AuthBodyText(p),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
