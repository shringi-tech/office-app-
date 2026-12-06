import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/config/app_config.dart';
import '../../core/l10n/l10n.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../repos.dart';

enum SessionStatus { unknown, signedOut, loadingProfile, needsVerification, ready }

class SessionState extends Equatable {
  final SessionStatus status;
  final String? uid;
  final AppUser? user;
  final PublicProfile? profile;

  const SessionState({this.status = SessionStatus.unknown, this.uid, this.user, this.profile});

  bool get isReady => status == SessionStatus.ready;

  SessionState copyWith({SessionStatus? status, String? uid, AppUser? user, PublicProfile? profile}) => SessionState(
        status: status ?? this.status,
        uid: uid ?? this.uid,
        user: user ?? this.user,
        profile: profile ?? this.profile,
      );

  @override
  List<Object?> get props => [status, uid, user, profile];
}

/// Owns the signed-in session for the whole app (AU-05, AU-08, AU-12).
///
/// Routing waits until both the auth state and the profile have loaded, so a
/// signed-in user is never sent to the sign-in screen on a cold start. While
/// signed in it applies the saved theme and language, keeps the presence
/// heartbeat running and registers the push token.
class SessionCubit extends Cubit<SessionState> {
  final Repos repos;
  StreamSubscription<String?>? _authSub;
  StreamSubscription<AppUser?>? _userSub;
  StreamSubscription<PublicProfile?>? _profileSub;
  Timer? _heartbeat;
  bool _pushStarted = false;

  /// Theme mode, restored from the device first and then from the profile.
  final ValueNotifier<String> themeMode;

  SessionCubit(this.repos)
      : themeMode = ValueNotifier(repos.prefs.getString('themeMode') ?? 'light'),
        super(const SessionState()) {
    L10n.setLanguage(repos.prefs.getString('language') ?? 'English');
    _authSub = repos.auth.authUid().listen(_onAuth);
  }

  String? get uid => state.uid;
  PublicProfile? get profile => state.profile;
  AppUser? get user => state.user;

  void _onAuth(String? uid) {
    _userSub?.cancel();
    _profileSub?.cancel();
    if (uid == null) {
      _stopBackground();
      emit(const SessionState(status: SessionStatus.signedOut));
      return;
    }
    emit(SessionState(status: SessionStatus.loadingProfile, uid: uid));
    _userSub = repos.profiles.watchMe(uid).listen((u) {
      _emitCombined(uid, u, state.profile);
      if (u != null) _applySettings(u.settings);
    }, onError: (_) {});
    _profileSub = repos.profiles.watchProfile(uid).listen((p) => _emitCombined(uid, state.user, p), onError: (_) {});
  }

  void _emitCombined(String uid, AppUser? u, PublicProfile? p) {
    if (isClosed) return;
    if (u == null || p == null) {
      emit(SessionState(status: SessionStatus.loadingProfile, uid: uid, user: u, profile: p));
      return;
    }
    final verified = u.emailVerified || repos.auth.isGoogleUser;
    final status = verified ? SessionStatus.ready : SessionStatus.needsVerification;
    emit(SessionState(status: status, uid: uid, user: u, profile: p));
    if (status == SessionStatus.ready) _startBackground(uid);
  }

  void _applySettings(UserSettings s) {
    if (s.themeMode != themeMode.value) {
      themeMode.value = s.themeMode;
      repos.prefs.setString('themeMode', s.themeMode);
    }
    if (s.language != L10n.language.value) {
      L10n.setLanguage(s.language);
      repos.prefs.setString('language', L10n.language.value);
    }
  }

  void _startBackground(String uid) {
    _heartbeat ??= Timer.periodic(AppConfig.presenceHeartbeat, (_) => repos.profiles.heartbeat(uid).catchError((_) {}));
    repos.profiles.heartbeat(uid).catchError((_) {});
    if (!_pushStarted) {
      _pushStarted = true;
      repos.push.start(uid).catchError((_) {});
    }
  }

  void _stopBackground() {
    _heartbeat?.cancel();
    _heartbeat = null;
    _pushStarted = false;
  }

  /// Saves settings on the device and in the profile (LC-01, PF-05).
  Future<void> updateSettings(UserSettings s) async {
    _applySettings(s);
    final u = state.user;
    if (u == null) return;
    emit(state.copyWith(user: u.copyWith(settings: s)));
    await repos.profiles.updateSettings(u.uid, s);
  }

  Future<void> setTheme(String mode) async {
    final u = state.user;
    themeMode.value = mode;
    await repos.prefs.setString('themeMode', mode);
    if (u != null) await updateSettings(u.settings.copyWith(themeMode: mode));
  }

  Future<void> setLanguage(String lang) async {
    L10n.setLanguage(lang);
    await repos.prefs.setString('language', L10n.language.value);
    final u = state.user;
    if (u != null) await updateSettings(u.settings.copyWith(language: L10n.language.value));
  }

  Future<void> markWalkthroughSeen() async {
    final u = state.user;
    if (u == null || u.hasSeenWalkthrough) return;
    emit(state.copyWith(user: u.copyWith(hasSeenWalkthrough: true)));
    await repos.profiles.setWalkthroughSeen(u.uid);
  }

  void updateLocalProfile(PublicProfile p) => emit(state.copyWith(profile: p));

  Future<void> signOut() async {
    final id = state.uid;
    if (id != null) await repos.push.stop(id).catchError((_) {});
    _stopBackground();
    await repos.auth.signOut();
  }

  @override
  Future<void> close() {
    _authSub?.cancel();
    _userSub?.cancel();
    _profileSub?.cancel();
    _heartbeat?.cancel();
    themeMode.dispose();
    return super.close();
  }
}

extension SessionX on BuildContext {
  SessionCubit get session => read<SessionCubit>();

  /// The signed-in uid. Only call below the ready gate.
  String get uid => read<SessionCubit>().state.uid ?? '';
  PublicProfile? get me => read<SessionCubit>().state.profile;
}

/// Helper to turn any exception into a message safe for the user.
String errorText(Object e) => e is AppException ? e.message : tr('Something went wrong. Please try again.');
