import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/call_cubit.dart';
import '../widgets/call_widgets.dart';

/// Voice or video call (CL-01 to CL-05).
class CallPage extends StatelessWidget {
  final String callId;
  const CallPage({super.key, required this.callId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => CallCubit(calls: ctx.repos.calls, profiles: ctx.repos.profiles, callId: callId, me: ctx.uid),
      child: const _CallView(),
    );
  }
}

class _CallView extends StatefulWidget {
  const _CallView();

  @override
  State<_CallView> createState() => _CallViewState();
}

class _CallViewState extends State<_CallView> {
  Timer? _closeTimer;

  // Video controllers are kept across rebuilds (the timer rebuilds every
  // second) and recreated only when the engine or remote user changes.
  VideoViewController? _local;
  RtcEngine? _localEngine;
  VideoViewController? _remote;
  int? _remoteUid;

  VideoViewController _localFor(RtcEngine e) {
    if (_local == null || _localEngine != e) {
      _localEngine = e;
      _local = VideoViewController(rtcEngine: e, canvas: const VideoCanvas(uid: 0));
    }
    return _local!;
  }

  VideoViewController _remoteFor(RtcEngine e, int uid, String channel) {
    if (_remote == null || _remoteUid != uid || _remote!.rtcEngine != e) {
      _remoteUid = uid;
      _remote = VideoViewController.remote(
        rtcEngine: e,
        canvas: VideoCanvas(uid: uid),
        connection: RtcConnection(channelId: channel),
      );
    }
    return _remote!;
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    super.dispose();
  }

  void _onState(BuildContext context, CallState s) {
    if (s.phase == CallPhase.ended && _closeTimer == null) {
      if (s.error != null) showOLSnack(context, s.error!);
      _closeTimer = Timer(const Duration(milliseconds: 1600), () {
        if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return BlocConsumer<CallCubit, CallState>(
      listenWhen: (a, b) => a.phase != b.phase,
      listener: _onState,
      builder: (context, s) {
        return PopScope(
          canPop: s.phase == CallPhase.ended,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) context.read<CallCubit>().hangUp();
          },
          child: Scaffold(
            backgroundColor: c.deep,
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(child: _stage(context, s)),
                  if (s.phase == CallPhase.permission || s.phase == CallPhase.permissionDenied)
                    const SizedBox.shrink()
                  else
                    _controls(context, s),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _statusWord(CallState s, String me) {
    if (s.phase == CallPhase.ended) {
      return switch (s.endStatus) {
        CallStatus.declined => tr('Declined'),
        CallStatus.missed => tr('Missed'),
        _ => tr('Call ended'),
      };
    }
    if (s.connected) return tr('Connected · {time}', {'time': _clock(s.elapsed)});
    final call = s.call;
    if (call == null || s.phase == CallPhase.loading) return tr('Calling');
    if (call.status == CallStatus.ringing) return call.callerId == me ? tr('Ringing') : tr('Connecting');
    if (call.status == CallStatus.accepted) return tr('Connecting');
    return tr('Calling');
  }

  static String _clock(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final sec = seconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
  }

  Widget _stage(BuildContext context, CallState s) {
    if (s.phase == CallPhase.permission || s.phase == CallPhase.permissionDenied) {
      return _permissionPanel(context, s);
    }
    final fg = callForeground(context);
    final c = context.ol;
    final cubit = context.read<CallCubit>();
    final engine = cubit.engine;
    final showRemoteVideo = s.isVideo && !s.simulated && engine != null && s.remoteUid != null && s.phase != CallPhase.ended;
    final showLocalBox = s.isVideo && s.cameraOn && s.phase != CallPhase.ended && (s.simulated || s.localJoined);
    final name = s.otherName.isEmpty ? (s.call?.callerName ?? '') : s.otherName;

    return Stack(
      children: [
        if (showRemoteVideo)
          Positioned.fill(
            child: AgoraVideoView(controller: _remoteFor(engine, s.remoteUid!, s.channel)),
          ),
        Positioned.fill(
          child: Align(
            alignment: showRemoteVideo ? Alignment.bottomCenter : Alignment.center,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!showRemoteVideo) ...[
                    CallAvatar(name: name, url: s.otherAvatar),
                    const SizedBox(height: 12),
                  ],
                  Text(name,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: OLType.serif, fontWeight: FontWeight.w600, fontSize: OLType.h1, color: fg)),
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(_statusWord(s, cubit.me),
                        textAlign: TextAlign.center, style: TextStyle(fontSize: OLType.body, color: fg, fontFamily: OLType.sans)),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (s.simulated && s.phase != CallPhase.ended)
          Positioned(
            left: 16,
            right: showLocalBox ? 136 : 16,
            top: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(OLGeometry.controlRadius)),
              child: Text(tr('Demo call: audio and video are simulated'),
                  style: TextStyle(color: c.ink, fontSize: OLType.body, fontWeight: FontWeight.w600, fontFamily: OLType.sans)),
            ),
          ),
        if (showLocalBox)
          Positioned(
            top: 24,
            right: 16,
            width: 104,
            height: 144,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: c.brand, border: Border.all(color: fg)),
              child: (!s.simulated && engine != null)
                  ? AgoraVideoView(controller: _localFor(engine))
                  : Center(child: Text(tr('You'), style: TextStyle(color: fg, fontSize: OLType.body))),
            ),
          ),
      ],
    );
  }

  Widget _permissionPanel(BuildContext context, CallState s) {
    final cubit = context.read<CallCubit>();
    final c = context.ol;
    final video = s.isVideo;
    final denied = s.phase == CallPhase.permissionDenied;
    final why = video
        ? tr('Office Lafada needs your microphone so the other person can hear you, and your camera so they can see you. They are used only during the call.')
        : tr('Office Lafada needs your microphone so the other person can hear you. It is used only during the call.');
    final refused = video
        ? tr('Microphone or camera access was refused, so the call cannot start. You can allow access in your device settings.')
        : tr('Microphone access was refused, so the call cannot start. You can allow access in your device settings.');
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: OLCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              OLHeading(denied ? tr('Access needed') : (video ? tr('Allow microphone and camera') : tr('Allow microphone')),
                  size: OLType.title),
              const SizedBox(height: 12),
              Text(denied ? refused : why, style: TextStyle(color: c.body, fontSize: OLType.body, height: 1.5)),
              const SizedBox(height: 20),
              if (!denied)
                OLButton(tr('Allow and continue'), onPressed: cubit.requestPermissions)
              else ...[
                if (s.permanentlyDenied)
                  OLButton(tr('Open settings'), onPressed: cubit.openSettings)
                else
                  OLButton(tr('Try again'), onPressed: cubit.requestPermissions),
              ],
              const SizedBox(height: 12),
              OLButton.outline(tr('End call'), onPressed: () => cubit.hangUp()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(BuildContext context, CallState s) {
    final cubit = context.read<CallCubit>();
    final live = s.phase == CallPhase.live;
    final ended = s.phase == CallPhase.ended;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 24),
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        spacing: 4,
        runSpacing: 12,
        children: [
          CallControlButton(
            icon: s.muted ? OLIcons.micOff : OLIcons.mic,
            label: tr('Mute'),
            active: s.muted,
            onPressed: live ? cubit.toggleMute : null,
          ),
          if (s.isVideo) ...[
            CallControlButton(
              icon: s.cameraOn ? OLIcons.videoCall : OLIcons.camOff,
              label: tr('Camera'),
              active: !s.cameraOn,
              onPressed: live ? cubit.toggleCamera : null,
            ),
            CallControlButton(
              icon: OLIcons.flip,
              label: tr('Switch'),
              onPressed: live && s.cameraOn ? cubit.switchCamera : null,
            ),
          ],
          CallControlButton(
            icon: OLIcons.speaker,
            label: tr('Speaker'),
            active: s.speakerOn,
            onPressed: live ? cubit.toggleSpeaker : null,
          ),
          CallControlButton(
            icon: OLIcons.endCall,
            label: tr('End'),
            gold: true,
            onPressed: ended ? null : () => cubit.hangUp(),
          ),
        ],
      ),
    );
  }
}
