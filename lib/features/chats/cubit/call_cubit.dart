import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

enum CallPhase {
  /// Waiting for the call document.
  loading,

  /// Explaining why the microphone (and camera) are needed (CL-03).
  permission,

  /// The person refused a permission.
  permissionDenied,

  /// Fetching the token and joining the channel.
  connecting,

  /// Joined (or simulated) and waiting for or talking to the other party.
  live,

  /// The call is over; the screen closes shortly.
  ended,
}

class CallState extends Equatable {
  final CallPhase phase;
  final CallSession? call;
  final String otherName;
  final String otherAvatar;
  final bool simulated;
  final bool muted;
  final bool cameraOn;
  final bool speakerOn;
  final bool localJoined;
  final int? remoteUid;
  final bool connected;
  final int elapsed;
  final CallStatus? endStatus;
  final bool permanentlyDenied;
  final String? error;
  final String channel;

  const CallState({
    this.phase = CallPhase.loading,
    this.call,
    this.otherName = '',
    this.otherAvatar = '',
    this.simulated = false,
    this.muted = false,
    this.cameraOn = true,
    this.speakerOn = false,
    this.localJoined = false,
    this.remoteUid,
    this.connected = false,
    this.elapsed = 0,
    this.endStatus,
    this.permanentlyDenied = false,
    this.error,
    this.channel = '',
  });

  bool get isVideo => call?.isVideo ?? false;

  CallState copyWith({
    CallPhase? phase,
    CallSession? call,
    String? otherName,
    String? otherAvatar,
    bool? simulated,
    bool? muted,
    bool? cameraOn,
    bool? speakerOn,
    bool? localJoined,
    int? remoteUid,
    bool clearRemote = false,
    bool? connected,
    int? elapsed,
    CallStatus? endStatus,
    bool? permanentlyDenied,
    String? error,
    String? channel,
  }) =>
      CallState(
        phase: phase ?? this.phase,
        call: call ?? this.call,
        otherName: otherName ?? this.otherName,
        otherAvatar: otherAvatar ?? this.otherAvatar,
        simulated: simulated ?? this.simulated,
        muted: muted ?? this.muted,
        cameraOn: cameraOn ?? this.cameraOn,
        speakerOn: speakerOn ?? this.speakerOn,
        localJoined: localJoined ?? this.localJoined,
        remoteUid: clearRemote ? null : (remoteUid ?? this.remoteUid),
        connected: connected ?? this.connected,
        elapsed: elapsed ?? this.elapsed,
        endStatus: endStatus ?? this.endStatus,
        permanentlyDenied: permanentlyDenied ?? this.permanentlyDenied,
        error: error ?? this.error,
        channel: channel ?? this.channel,
      );

  @override
  List<Object?> get props => [
        phase,
        call,
        call?.status,
        otherName,
        otherAvatar,
        simulated,
        muted,
        cameraOn,
        speakerOn,
        localJoined,
        remoteUid,
        connected,
        elapsed,
        endStatus,
        permanentlyDenied,
        error,
        channel,
      ];
}

/// One voice or video call (CL-01 to CL-05). Joins Agora when the server
/// issues a real App Identifier; otherwise runs a clearly labelled simulation.
class CallCubit extends Cubit<CallState> {
  final CallRepository calls;
  final ProfileRepository profiles;
  final String callId;
  final String me;

  StreamSubscription<CallSession?>? _callSub;
  Timer? _ticker;
  RtcEngine? _engine;
  bool _started = false;
  bool _profileLoaded = false;
  bool _released = false;

  CallCubit({required this.calls, required this.profiles, required this.callId, required this.me})
      : super(const CallState()) {
    _callSub = calls.watchCall(callId).listen(_onCall, onError: (Object e) {
      if (state.phase == CallPhase.loading) {
        _finish(CallStatus.ended, error: errorText(e));
      }
    });
  }

  RtcEngine? get engine => _engine;

  bool get _isFinished => state.phase == CallPhase.ended;

  Future<void> _onCall(CallSession? call) async {
    if (_isFinished) return;
    if (call == null) {
      _finish(CallStatus.ended);
      return;
    }
    emit(state.copyWith(call: call));
    switch (call.status) {
      case CallStatus.declined:
      case CallStatus.missed:
      case CallStatus.ended:
        _finish(call.status);
        return;
      case CallStatus.accepted:
        _updateConnected();
      case CallStatus.ringing:
        break;
    }
    if (!_profileLoaded) {
      _profileLoaded = true;
      _loadOther(call);
      await _checkPermissions(call);
    }
  }

  Future<void> _loadOther(CallSession call) async {
    final otherUid = call.callerId == me ? call.calleeId : call.callerId;
    if (call.callerId != me) {
      emit(state.copyWith(otherName: call.callerName, otherAvatar: call.callerAvatar));
    }
    try {
      final p = await profiles.getProfile(otherUid);
      if (p != null && !isClosed) emit(state.copyWith(otherName: p.name, otherAvatar: p.profilePicUrl));
    } catch (_) {
      // The name is optional on this screen.
    }
  }

  List<Permission> _needed(CallSession call) => [Permission.microphone, if (call.isVideo) Permission.camera];

  Future<void> _checkPermissions(CallSession call) async {
    if (kIsWeb) {
      await _start();
      return;
    }
    try {
      var allGranted = true;
      for (final p in _needed(call)) {
        if (!await p.isGranted) allGranted = false;
      }
      if (allGranted) {
        await _start();
      } else if (!isClosed) {
        emit(state.copyWith(phase: CallPhase.permission));
      }
    } catch (_) {
      // Platforms without runtime permissions.
      await _start();
    }
  }

  /// Requests the permissions after the explanation was shown (CL-03).
  Future<void> requestPermissions() async {
    final call = state.call;
    if (call == null || _isFinished) return;
    try {
      final result = await _needed(call).request();
      if (isClosed) return;
      final granted = result.values.every((s) => s.isGranted || s.isLimited);
      if (granted) {
        await _start();
      } else {
        final permanent = result.values.any((s) => s.isPermanentlyDenied || s.isRestricted);
        emit(state.copyWith(phase: CallPhase.permissionDenied, permanentlyDenied: permanent));
      }
    } catch (_) {
      await _start();
    }
  }

  Future<void> openSettings() => openAppSettings();

  Future<void> _start() async {
    if (_started || isClosed || _isFinished) return;
    _started = true;
    final call = state.call!;
    emit(state.copyWith(phase: CallPhase.connecting, speakerOn: call.isVideo, cameraOn: call.isVideo));
    final CallToken token;
    try {
      token = await calls.token(callId);
    } catch (e) {
      if (isClosed) return;
      await hangUp(error: errorText(e));
      return;
    }
    if (isClosed || _isFinished) return;
    if (token.appId.isEmpty) {
      emit(state.copyWith(phase: CallPhase.live, simulated: true, localJoined: true, channel: token.channel));
      _updateConnected();
      return;
    }
    try {
      await _joinAgora(token, call.isVideo);
      if (!isClosed && !_isFinished) emit(state.copyWith(phase: CallPhase.live, channel: token.channel));
    } catch (e) {
      if (isClosed) return;
      await hangUp(error: tr('Could not connect the call. Please try again.'));
    }
  }

  Future<void> _joinAgora(CallToken token, bool isVideo) async {
    final engine = createAgoraRtcEngine();
    _engine = engine;
    await engine.initialize(RtcEngineContext(
      appId: token.appId,
      channelProfile: ChannelProfileType.channelProfileCommunication,
    ));
    engine.registerEventHandler(RtcEngineEventHandler(
      onJoinChannelSuccess: (connection, elapsed) {
        if (!isClosed) emit(state.copyWith(localJoined: true));
      },
      onUserJoined: (connection, remoteUid, elapsed) {
        if (isClosed) return;
        emit(state.copyWith(remoteUid: remoteUid));
        _updateConnected();
      },
      onUserOffline: (connection, remoteUid, reason) {
        // The other party left or dropped: clean up the call (CL-05).
        if (!isClosed) hangUp();
      },
      onConnectionStateChanged: (connection, connState, reason) {
        if (connState == ConnectionStateType.connectionStateFailed && !isClosed) {
          hangUp(error: tr('The connection was lost.'));
        }
      },
    ));
    if (isVideo) {
      await engine.enableVideo();
      await engine.startPreview();
    } else {
      await engine.disableVideo();
    }
    await engine.setEnableSpeakerphone(isVideo);
    await engine.joinChannel(
      token: token.token,
      channelId: token.channel,
      uid: token.uid,
      options: ChannelMediaOptions(
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        channelProfile: ChannelProfileType.channelProfileCommunication,
        publishMicrophoneTrack: true,
        publishCameraTrack: isVideo,
        autoSubscribeAudio: true,
        autoSubscribeVideo: isVideo,
      ),
    );
  }

  void _updateConnected() {
    if (isClosed || _isFinished || state.connected) return;
    final accepted = state.call?.status == CallStatus.accepted;
    final ready = state.phase == CallPhase.live && (state.simulated || state.remoteUid != null);
    if (!accepted || !ready) return;
    emit(state.copyWith(connected: true, elapsed: 0));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isClosed) emit(state.copyWith(elapsed: state.elapsed + 1));
    });
  }

  Future<void> toggleMute() async {
    final next = !state.muted;
    emit(state.copyWith(muted: next));
    try {
      await _engine?.muteLocalAudioStream(next);
    } catch (_) {}
  }

  Future<void> toggleCamera() async {
    final next = !state.cameraOn;
    emit(state.copyWith(cameraOn: next));
    try {
      await _engine?.enableLocalVideo(next);
      await _engine?.muteLocalVideoStream(!next);
    } catch (_) {}
  }

  Future<void> switchCamera() async {
    try {
      await _engine?.switchCamera();
    } catch (_) {}
  }

  Future<void> toggleSpeaker() async {
    final next = !state.speakerOn;
    emit(state.copyWith(speakerOn: next));
    try {
      await _engine?.setEnableSpeakerphone(next);
    } catch (_) {}
  }

  /// Ends the call for both parties (CL-04, CL-05).
  Future<void> hangUp({String? error}) async {
    if (_isFinished) return;
    _finish(CallStatus.ended, error: error);
    try {
      await calls.setStatus(callId, CallStatus.ended);
    } catch (_) {
      // The other side or the server also closes calls that go quiet.
    }
  }

  void _finish(CallStatus status, {String? error}) {
    if (_isFinished || isClosed) return;
    _ticker?.cancel();
    emit(state.copyWith(phase: CallPhase.ended, endStatus: status, error: error));
    _releaseEngine();
  }

  Future<void> _releaseEngine() async {
    if (_released) return;
    _released = true;
    final e = _engine;
    _engine = null;
    if (e == null) return;
    try {
      await e.leaveChannel();
    } catch (_) {}
    try {
      await e.release();
    } catch (_) {}
  }

  @override
  Future<void> close() async {
    _ticker?.cancel();
    await _callSub?.cancel();
    final status = state.call?.status;
    if (!_isFinished && (status == CallStatus.ringing || status == CallStatus.accepted)) {
      // Closing the screen hangs up (CL-05).
      calls.setStatus(callId, CallStatus.ended).catchError((_) {});
    }
    await _releaseEngine();
    return super.close();
  }
}
