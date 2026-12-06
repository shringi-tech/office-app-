// Shared helpers for the Firebase repositories: error mapping to
// user-safe AppException messages, callable invocation and small utilities.

import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../repositories/repositories.dart';

const genericError = 'Something went wrong. Try again.';
const offlineError = 'You appear to be offline. Check your connection and try again.';
const tooManyError = 'Too many attempts. Try again later.';

/// Converts any thrown object into an [AppException] with a short, plain
/// message. Raw exception text is never surfaced. [messages] overrides the
/// message for specific error codes in the caller's context.
AppException mapError(Object e, {Map<String, String> messages = const {}}) {
  if (e is AppException) return e;
  if (e is TimeoutException) return const AppException('The request timed out. Try again.', code: 'timeout');
  if (e is GoogleSignInException) {
    if (e.code == GoogleSignInExceptionCode.canceled) {
      return const AppException('Sign-in cancelled', code: 'cancelled');
    }
    return const AppException('Google sign-in failed. Try again.', code: 'google');
  }
  if (e is FirebaseFunctionsException && e.details is Map) {
    // Server-side content screening (PRD CF-05 and section 11 privacy).
    final reason = (e.details as Map)['reason'];
    if (reason == 'support') {
      return AppException(
          (e.message ?? '').isNotEmpty
              ? e.message!
              : 'Your post was not published. If you are going through something difficult, please talk to someone you trust or call Tele-MANAS on 14416.',
          code: 'support');
    }
    if (reason == 'moderation') {
      return const AppException('Your post includes words that are not allowed here. Please rephrase it.', code: 'moderation');
    }
  }
  if (e is FirebaseException) {
    final code = e.code;
    final override = messages[code];
    if (override != null) return AppException(override, code: code);
    if (e is FirebaseAuthException) return AppException(_authMessage(code), code: _authCode(code));
    if (e is FirebaseFunctionsException) return AppException(_commonMessage(code), code: code);
    return AppException(_commonMessage(code), code: code == 'canceled' ? 'cancelled' : code);
  }
  final override = messages['unknown'];
  return AppException(override ?? genericError);
}

String _authCode(String code) => switch (code) {
      'popup-closed-by-user' || 'cancelled-popup-request' || 'web-context-cancelled' => 'cancelled',
      _ => code,
    };

String _authMessage(String code) => switch (code) {
      'wrong-password' || 'user-not-found' || 'invalid-credential' || 'invalid-login-credentials' => 'Wrong email or password',
      'invalid-email' => 'Enter a valid email address',
      'email-already-in-use' => 'An account already exists with that email',
      'weak-password' => 'Choose a stronger password (at least 6 characters)',
      'user-disabled' => 'This account has been disabled',
      'too-many-requests' => tooManyError,
      'network-request-failed' => offlineError,
      'requires-recent-login' => 'Please sign in again to continue',
      'account-exists-with-different-credential' => 'This email is already linked to another sign-in method',
      'popup-closed-by-user' || 'cancelled-popup-request' || 'web-context-cancelled' => 'Sign-in cancelled',
      'popup-blocked' => 'Allow pop-ups for this site and try again',
      'user-mismatch' => 'That account does not match the signed-in user',
      'operation-not-allowed' => 'This sign-in method is not available',
      _ => genericError,
    };

String _commonMessage(String code) => switch (code) {
      'permission-denied' || 'unauthorized' => 'You do not have permission to do that',
      'unauthenticated' || 'unauthorized-app' => 'Please sign in again',
      'unavailable' || 'retry-limit-exceeded' || 'network-request-failed' => offlineError,
      'deadline-exceeded' => 'The request timed out. Try again.',
      'resource-exhausted' || 'quota-exceeded' => tooManyError,
      'not-found' || 'object-not-found' => 'That item no longer exists',
      'already-exists' => 'That already exists',
      'canceled' || 'cancelled' => 'Cancelled',
      'invalid-argument' => 'Please check what you entered and try again',
      _ => genericError,
    };

/// Runs [body] and rethrows any failure as an [AppException].
Future<T> guard<T>(Future<T> Function() body, {Map<String, String> messages = const {}}) async {
  try {
    return await body();
  } catch (e) {
    throw mapError(e, messages: messages);
  }
}

/// Maps stream errors to [AppException].
Stream<T> guardStream<T>(Stream<T> s) => s.transform(StreamTransformer<T, T>.fromHandlers(
      handleError: (e, st, sink) => sink.addError(mapError(e), st),
    ));

/// Calls a callable function (region us-central1) and returns its result map.
Future<Map<String, dynamic>> callFunction(String name,
    {Map<String, dynamic>? data, Map<String, String> messages = const {}}) {
  return guard(() async {
    final res = await FirebaseFunctions.instance.httpsCallable(name).call<dynamic>(data ?? const <String, dynamic>{});
    final out = res.data;
    if (out is Map) return out.map((k, v) => MapEntry('$k', v));
    return <String, dynamic>{};
  }, messages: messages);
}

/// The signed-in uid, or an [AppException] when signed out.
String requireUid() {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) throw const AppException('Please sign in again', code: 'unauthenticated');
  return uid;
}

/// True on platforms where flutter_image_compress and FCM are not supported.
bool get isDesktopUnsupported =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.windows || defaultTargetPlatform == TargetPlatform.linux);

/// Normalises a username to its lower-case key without "@".
String usernameKey(String username) => username.trim().replaceFirst(RegExp('^@+'), '').toLowerCase();
