import 'package:flutter/material.dart';

import 'translations.dart';

/// Language support (PRD LC-01 to LC-03).
///
/// Every user-facing string goes through [tr]. A language is offered in
/// Settings only when the translation table covers every key, so users never
/// see a half-translated interface. Arabic switches the app to right to left
/// through Flutter's own localisation delegates.
class L10n {
  L10n._();

  static const Map<String, Locale> _locales = {
    'English': Locale('en'),
    'Spanish': Locale('es'),
    'Hindi': Locale('hi'),
    'French': Locale('fr'),
    'German': Locale('de'),
    'Chinese': Locale('zh'),
    'Arabic': Locale('ar'),
    'Japanese': Locale('ja'),
    'Russian': Locale('ru'),
    'Portuguese': Locale('pt'),
    'Italian': Locale('it'),
    'Korean': Locale('ko'),
    'Turkish': Locale('tr'),
    'Dutch': Locale('nl'),
    'Swedish': Locale('sv'),
    'Vietnamese': Locale('vi'),
    'Thai': Locale('th'),
  };

  static final ValueNotifier<String> language = ValueNotifier('English');

  static List<Locale> get supportedLocales => _locales.values.toList();

  static Locale localeFor(String lang) => _locales[lang] ?? const Locale('en');

  /// Languages with complete coverage of the translation table.
  static List<String> get availableLanguages {
    return _locales.keys.where((lang) {
      if (lang == 'English') return true;
      return kTranslations.values.every((m) => (m[lang] ?? '').isNotEmpty);
    }).toList();
  }

  static void setLanguage(String lang) {
    language.value = availableLanguages.contains(lang) ? lang : 'English';
  }
}

/// Translate an English source string into the current language.
/// Supports simple `{name}` placeholders through [args].
String tr(String key, [Map<String, String> args = const {}]) {
  final lang = L10n.language.value;
  var out = lang == 'English' ? key : (kTranslations[key]?[lang] ?? key);
  args.forEach((k, v) => out = out.replaceAll('{$k}', v));
  return out;
}
