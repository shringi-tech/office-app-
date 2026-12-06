import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/repos.dart';
import 'core/config/app_config.dart';
import 'data/demo/demo_repos.dart';
import 'data/firebase/firebase_repos.dart';
import 'data/local_prefs.dart';
import 'firebase_options.dart';

/// Initialises everything exactly once (AU-08), then runs the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repos = await bootstrap();
  runApp(OfficeLafadaApp(repos: repos));
}

/// Builds the repositories: Firebase normally, demo data when compiled with
/// `--dart-define=DEMO=true` or when Firebase is unavailable on this platform.
Future<Repos> bootstrap() async {
  final prefs = SharedLocalPrefs();
  await prefs.init();

  if (!AppConfig.isDemo) {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      await _activateAppCheck();
      return await createFirebaseRepos(prefs);
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase unavailable, starting demo mode: $e');
      AppConfig.forceDemo();
    }
  }
  return createDemoRepos(prefs);
}

Future<void> _activateAppCheck() async {
  try {
    if (kIsWeb) {
      if (AppConfig.appCheckWebKey.isEmpty) return;
      await FirebaseAppCheck.instance.activate(providerWeb: ReCaptchaV3Provider(AppConfig.appCheckWebKey));
    } else if (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS) {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode ? const AndroidDebugProvider() : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode ? const AppleDebugProvider() : const AppleAppAttestProvider(),
      );
    }
  } catch (e) {
    if (kDebugMode) debugPrint('App Check activation failed: $e');
  }
}
