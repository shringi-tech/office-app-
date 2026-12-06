import 'package:flutter_test/flutter_test.dart';
import 'package:office_lafada/app/app.dart';
import 'package:office_lafada/core/config/app_config.dart';
import 'package:office_lafada/core/utils/formatters.dart';
import 'package:office_lafada/data/demo/demo_repos.dart';
import 'package:office_lafada/data/local_prefs.dart';
import 'package:office_lafada/data/mail_templates.dart';
import 'package:office_lafada/data/models/models.dart';

void main() {
  group('Validation (AU-06, PF-02)', () {
    test('email accepts plus signs and long top-level domains', () {
      expect(validateEmail('a.b+work@company.technology'), isNull);
      expect(validateEmail('not-an-email'), isNotNull);
    });
    test('passwords are not trimmed and need 8 characters', () {
      expect(validatePassword(' abcdefg'), isNull);
      expect(validatePassword('short'), isNotNull);
    });
    test('usernames are canonical and validated', () {
      expect(canonicalUsername('@@Alex_Riv'), 'alex_riv');
      expect(validateUsername('ab'), isNotNull);
      expect(validateUsername('alex.riv'), isNull);
    });
  });

  group('Smart Mail category detection (SM-05)', () {
    test('matches whole words only', () {
      expect(detectMailCategory('I bought a banana split'), 'general');
      expect(detectMailCategory('mujhe bukhar hai, chutti chahiye'), 'sick');
    });
    test('apology wins over extension', () {
      expect(detectMailCategory('Sorry, I need to extend the deadline'), 'apology');
    });
    test('five tones, signed with the sender name, short mode keeps whole sentences', () {
      final r = localMailTemplates(
          rawText: 'decline extra work', mode: 'generate', length: 'Short', variation: 1, greeting: 'formal', senderName: 'Priya Sharma');
      expect(r.emails, hasLength(5));
      expect(r.emails.every((e) => e.text.endsWith('Priya Sharma')), isTrue);
      expect(r.emails.any((e) => e.text.contains('...')), isFalse);
    });
  });

  test('chat ids are the sorted pair and the other participant comes from the array (MS-04)', () {
    expect(chatIdFor('std_1', 'emp_1'), 'emp_1_std_1');
    const chat = Chat(id: 'emp_1_std_1', participants: ['emp_1', 'std_1']);
    expect(chat.otherOf('std_1'), 'emp_1');
  });

  testWidgets('App starts in demo mode and shows the splash brand', (tester) async {
    AppConfig.forceDemo();
    final prefs = SharedLocalPrefs();
    final repos = createDemoRepos(prefs);
    await tester.pumpWidget(OfficeLafadaApp(repos: repos));
    await tester.pump();
    expect(find.text('Office Lafada'), findsWidgets);
  });
}
