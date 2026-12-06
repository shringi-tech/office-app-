/// Build-time and run-time configuration.
///
/// Demo mode runs the app on seeded in-memory data without Firebase. It is
/// enabled only by compiling with `--dart-define=DEMO=true`, or automatically
/// when Firebase cannot be initialised on the current platform (for example in
/// widget tests). Demo shortcuts never exist in a normal production build.
class AppConfig {
  AppConfig._();

  static const bool demoFlag = bool.fromEnvironment('DEMO', defaultValue: false);

  /// Agora App ID is supplied at build time, never stored in source.
  /// `flutter run --dart-define=AGORA_APP_ID=xxxx`
  static const String agoraAppId = String.fromEnvironment('AGORA_APP_ID', defaultValue: '');

  /// reCAPTCHA v3 site key for App Check on the web.
  static const String appCheckWebKey = String.fromEnvironment('APP_CHECK_WEB_KEY', defaultValue: '');

  /// Google Sign-In server (web) client ID, needed on Android.
  static const String googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID', defaultValue: '');

  static bool _demo = demoFlag;
  static bool get isDemo => _demo;
  static void forceDemo() => _demo = true;

  /// Product limits from the PRD.
  static const int feedPageSize = 10;
  static const int maxImageBytes = 10 * 1024 * 1024;
  static const int maxVideoBytes = 100 * 1024 * 1024;
  static const int minAge = 13;
  static const int maxAge = 100;
  static const int searchLimit = 20;
  static const Duration searchDebounce = Duration(milliseconds: 300);
  static const Duration presenceHeartbeat = Duration(seconds: 60);
  static const Duration onlineWindow = Duration(minutes: 2);
}
