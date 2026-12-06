// Local Smart Mail templates. Used in demo builds and, clearly labelled, when
// the generateEmails function is unavailable (PRD SM-05, SM-06, SM-10).

import 'models/models.dart';

/// Tones per category (PRD Appendix B).
const Map<String, List<String>> mailTones = {
  'decline': ['Direct Decline', 'Polite Decline', 'Formal Decline', 'Brief Decline', 'Alternative Proposal'],
  'salary': ['Direct Raise Request', 'Polite Raise Request', 'Formal Raise Request', 'Brief Raise Request', 'Performance-Based Raise'],
  'sick': ['Standard Leave', 'Urgent Leave', 'Brief Sick Leave', 'Medical Leave', 'Casual Leave'],
  'extension': ['Polite Extension', 'Detailed Extension', 'Brief Extension', 'Client-Facing Extension', 'Collaborative Extension'],
  'apology': ['Sincere Apology', 'Action-Oriented Apology', 'Brief Apology', 'Formal Apology', 'Client or Partner Apology'],
  'general': ['Polite Decline', 'Request Extension', 'Status Update', 'Apology', 'Escalation'],
};

const Map<String, String> mailCategoryLabels = {
  'decline': 'Decline',
  'salary': 'Salary',
  'sick': 'Sick leave',
  'extension': 'Extension',
  'apology': 'Apology',
  'general': 'General',
};

/// Keyword lists matched as whole words or phrases. Order of [_priority]
/// decides ties: apology wins over extension (SM-05).
const Map<String, List<String>> _keywords = {
  'apology': ['sorry', 'galti', 'apologize', 'apologise', 'apology', 'mistake', 'oversight', 'maafi', 'maaf'],
  'sick': ['bimar', 'sick', 'fever', 'bukhar', 'illness', 'unwell', 'headache', 'migraine', 'chutti', 'leave', 'absent'],
  'salary': ['salary', 'raise', 'increment', 'paisa', 'hike', 'pay raise', 'appraisal', 'bada do', 'badha do'],
  'decline': [
    'nhi karta', 'nahi karta', 'nhi karunga', 'nahi karunga', 'nhi kar sakta', 'nahi kar sakta', 'nhi krunga', 'nahi krunga',
    'nhi krta', 'nahi krta', 'cannot do', "can't do", 'unable to do', 'unable to work on', 'decline', 'reject', 'refuse', 'not doing',
  ],
  'extension': ['extension', 'deadline', 'deodline', 'delay', 'extra day', 'more time', 'extend', 'postpone', 'push back'],
};

const List<String> _priority = ['apology', 'sick', 'salary', 'decline', 'extension'];

/// Detects the category from whole words in the full input.
String detectMailCategory(String raw) {
  final text = ' ${raw.toLowerCase().replaceAll(RegExp(r"[^a-z0-9'%\s]"), ' ').replaceAll(RegExp(r'\s+'), ' ')} ';
  for (final cat in _priority) {
    for (final k in _keywords[cat]!) {
      if (text.contains(' $k ')) return cat;
    }
  }
  return 'general';
}

String _illness(String lower) {
  bool has(String w) => RegExp('\\b$w\\b').hasMatch(lower);
  if (has('fever') || has('bukhar')) return 'a fever';
  if (has('cold') || has('flu') || has('cough')) return 'a severe cold and cough';
  if (has('headache') || has('migraine')) return 'a severe migraine';
  if (has('stomach') || lower.contains('food poisoning')) return 'a stomach infection';
  if (has('accident') || has('injury')) return 'a minor injury';
  return 'a sudden illness';
}

String _extension(String lower) {
  if (RegExp(r'\b(2|two) days\b').hasMatch(lower)) return 'two additional days';
  if (RegExp(r'\b(a week|one week|7 days)\b').hasMatch(lower)) return 'one week';
  if (RegExp(r'\b(tomorrow|kal)\b').hasMatch(lower)) return 'one additional day';
  return 'one additional day';
}

String _raise(String lower) {
  final m = RegExp(r'\b(\d{1,2})\s?(%|percent|per cent)').firstMatch(lower);
  return m == null ? 'a salary review' : 'a revision of ${m.group(1)} per cent';
}

Map<String, String> _bodies(String cat, String lower) {
  final ill = _illness(lower);
  final ext = _extension(lower);
  final raise = _raise(lower);
  switch (cat) {
    case 'decline':
      return {
        'Direct Decline': 'I am writing to let you know that I cannot take on this task. My current workload is fully committed, and accepting it would delay other active projects.',
        'Polite Decline': 'Thank you for considering me for this task. Because of my current project commitments and tight timelines, I am unable to take on additional work at this stage. I would be glad to help on a future occasion.',
        'Formal Decline': 'Please accept this email as formal notice that I must decline the proposed assignment. My existing obligations and scheduled deliverables leave me without the capacity to meet the required timeline.',
        'Brief Decline': 'Thank you for reaching out. I am unable to take this on right now because of prior commitments.',
        'Alternative Proposal': 'While I cannot take on the task as requested, I could review a draft next week, or take it on fully from next Monday if that timing works for you.',
      };
    case 'salary':
      return {
        'Direct Raise Request': 'I am writing to request a meeting to discuss $raise. My role has grown over the past year, and I would like my compensation to reflect that.',
        'Polite Raise Request': 'I would be grateful if we could schedule a short meeting to discuss my current compensation. I value my work here and would like to align my salary with my contribution.',
        'Formal Raise Request': 'I am writing to formally request a compensation review. Over the past year I have taken on additional responsibilities and delivered key milestones, and I would appreciate a review of my salary accordingly.',
        'Brief Raise Request': 'Could we set aside ten minutes this week to discuss my recent performance and a possible salary revision?',
        'Performance-Based Raise': 'Following the successful delivery of our recent project and my performance targets, I would like to propose a review of my salary to reflect my contribution and current market rates.',
      };
    case 'sick':
      return {
        'Standard Leave': 'I am unwell with $ill and would like to request sick leave for today. I will check my email periodically for anything urgent.',
        'Urgent Leave': 'I need to request urgent sick leave for today because of $ill. I am unable to work, and my colleagues can be contacted for anything pressing.',
        'Brief Sick Leave': 'I am down with $ill today and will need to take a sick day. I expect to be back tomorrow.',
        'Medical Leave': 'Because of $ill, I am unfit to work today. I will consult a doctor and can share a medical certificate if required.',
        'Casual Leave': 'I would like to request casual leave for today to attend to a health matter related to $ill. I will catch up on pending work tomorrow.',
      };
    case 'extension':
      return {
        'Polite Extension': 'We have encountered some unexpected complexity on the current work. I would be grateful if the deadline could be extended by $ext.',
        'Detailed Extension': 'I am writing to request an extension of $ext. We have run into technical issues during integration testing and want to make sure everything is stable before delivery.',
        'Brief Extension': 'Could we move the deadline by $ext? We need a little more time to finish testing.',
        'Client-Facing Extension': 'To make sure we deliver work that meets your expectations, we have extended our final quality checks. We would appreciate an extension of $ext to the delivery date.',
        'Collaborative Extension': 'Would it be possible to extend our deadline by $ext? This would let us include the recent team feedback properly. Please let me know if this works for you.',
      };
    case 'apology':
      return {
        'Sincere Apology': 'Please accept my sincere apologies for the oversight. I take full responsibility and am taking immediate steps to put it right.',
        'Action-Oriented Apology': 'I apologise for the recent issue. I have identified the cause, corrected it, and put a check in place so it does not happen again.',
        'Brief Apology': 'I am sorry for the oversight. It has been fixed, and I will make sure it does not happen again.',
        'Formal Apology': 'Please accept this email as a formal apology for the errors in the recent deliverable. We are reviewing our quality checks to prevent a repeat.',
        'Client or Partner Apology': 'We sincerely apologise for the inconvenience caused. The issue has been resolved, and your satisfaction remains our priority.',
      };
    default:
      return {
        'Polite Decline': 'Thank you for reaching out. I am unable to help with this particular request at present, and I hope you find a suitable solution.',
        'Request Extension': 'I would appreciate a short extension on the assigned task so that I can complete it to the right standard.',
        'Status Update': 'I wanted to share a quick update. The draft is mostly complete and I am reviewing the final details. I will share the results shortly.',
        'Apology': 'I apologise for the delay and any inconvenience caused. I am treating this as a priority and will update you soon.',
        'Escalation': 'I am writing to bring an urgent issue to your attention. We have hit a blocker that needs management input. Please let me know when you are free to discuss it.',
      };
  }
}

/// Builds five emails for the detected category. Short mode keeps the first
/// complete sentence; Long mode adds an opening and a closing sentence.
MailResult localMailTemplates({
  required String rawText,
  required String mode,
  required String length,
  required int variation,
  required String greeting,
  required String senderName,
  String recipientName = '',
}) {
  final cat = detectMailCategory(rawText);
  final lower = rawText.toLowerCase();
  final bodies = _bodies(cat, lower);
  final v = ((variation - 1) % 3) + 1;
  final hello = greeting == 'firstName' && recipientName.trim().isNotEmpty ? 'Dear ${recipientName.trim()},' : 'Dear Sir or Madam,';
  final sign = senderName.trim().isEmpty ? 'Thanks and regards' : 'Thanks and regards,\n${senderName.trim()}';

  final emails = <GeneratedEmail>[];
  for (final tone in mailTones[cat]!) {
    var body = bodies[tone] ?? '';
    if (v == 2) {
      body = body.replaceAll('I am writing to', 'This email is to').replaceAll('Thank you', 'Many thanks');
    } else if (v == 3) {
      body = body.replaceAll('I am writing to', 'I wanted to').replaceAll('grateful', 'thankful');
    }
    if (mode == 'correct') {
      body = 'Following up on my earlier note: $body';
    }
    if (length == 'Short') {
      final m = RegExp(r'^.*?[.?!](\s|$)').firstMatch(body);
      body = (m?.group(0) ?? body).trim();
    } else if (length == 'Long') {
      body = 'I hope this message finds you well.\n\n$body\n\nPlease let me know if you need any further detail, or if a short call would help.';
    }
    emails.add(GeneratedEmail(tone, '$hello\n\n$body\n\n$sign'));
  }
  return MailResult(category: cat, emails: emails, fromFallback: true);
}
