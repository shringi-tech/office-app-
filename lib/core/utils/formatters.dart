import 'package:intl/intl.dart';

import '../l10n/l10n.dart';

/// Relative time for feeds and lists: "Just now", "5 min ago", "2 h ago",
/// "Yesterday", then the date in dd-MMM-yy.
String timeAgo(DateTime? t, {DateTime? now}) {
  if (t == null) return '';
  final n = now ?? DateTime.now();
  final d = n.difference(t);
  if (d.inSeconds < 60) return tr('Just now');
  if (d.inMinutes < 60) return tr('{n} min ago', {'n': '${d.inMinutes}'});
  if (d.inHours < 24) return tr('{n} h ago', {'n': '${d.inHours}'});
  if (d.inDays == 1) return tr('Yesterday');
  if (d.inDays < 7) return tr('{n} days ago', {'n': '${d.inDays}'});
  return shortDate(t);
}

/// Table and list date format: 18-Nov-26.
String shortDate(DateTime? t) => t == null ? '' : DateFormat('dd-MMM-yy').format(t);

/// Clock time for chat bubbles: 14:05.
String clockTime(DateTime? t) => t == null ? '' : DateFormat('HH:mm').format(t);

/// Indian grouping for counts: 1,24,500.
String countFormat(int n) => NumberFormat.decimalPattern('en_IN').format(n);

/// Last-seen text from a presence timestamp.
String presenceText(DateTime? lastSeen, {Duration window = const Duration(minutes: 2)}) {
  if (lastSeen == null) return tr('Offline');
  final d = DateTime.now().difference(lastSeen);
  if (d <= window) return tr('Online');
  if (d.inMinutes < 15) return tr('Away');
  return tr('Last seen {t}', {'t': timeAgo(lastSeen)});
}

bool isOnline(DateTime? lastSeen, {Duration window = const Duration(minutes: 2)}) =>
    lastSeen != null && DateTime.now().difference(lastSeen) <= window;

/// Email validation that accepts plus signs and long top-level domains (AU-06).
final RegExp emailPattern = RegExp(r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$");

String? validateEmail(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return tr('Enter your email address');
  if (!emailPattern.hasMatch(s)) return tr('Enter a valid email address');
  return null;
}

/// Passwords are never trimmed (AU-06).
String? validatePassword(String? v) {
  final s = v ?? '';
  if (s.isEmpty) return tr('Enter a password');
  if (s.length < 8) return tr('Use at least 8 characters');
  return null;
}

/// Canonical username: lower-case handle without the at sign, 3 to 20 chars
/// of letters, digits, dot and underscore (PF-02).
String canonicalUsername(String raw) => raw.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();

String? validateUsername(String? v) {
  final s = canonicalUsername(v ?? '');
  if (s.length < 3) return tr('Use at least 3 characters');
  if (s.length > 20) return tr('Use at most 20 characters');
  if (!RegExp(r'^[a-z0-9._]+$').hasMatch(s)) return tr('Use letters, numbers, dots and underscores only');
  return null;
}
