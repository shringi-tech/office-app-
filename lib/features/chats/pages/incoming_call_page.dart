import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../cubit/incoming_call_cubit.dart';
import '../widgets/call_widgets.dart';

/// Ringing screen with Accept and Decline (CL-02). Closes by itself when the
/// call stops ringing.
class IncomingCallPage extends StatelessWidget {
  final String callId;
  const IncomingCallPage({super.key, required this.callId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => IncomingCallCubit(calls: ctx.repos.calls, callId: callId),
      child: _IncomingView(callId: callId),
    );
  }
}

class _IncomingView extends StatelessWidget {
  final String callId;
  const _IncomingView({required this.callId});

  void _close(BuildContext context) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      AppNav.toHomeReplace(context);
    }
  }

  Future<void> _accept(BuildContext context) async {
    try {
      await context.read<IncomingCallCubit>().accept();
      if (!context.mounted) return;
      Navigator.of(context).pushReplacementNamed(Routes.call, arguments: callId);
    } catch (e) {
      if (!context.mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  Future<void> _decline(BuildContext context) async {
    try {
      await context.read<IncomingCallCubit>().decline();
      if (!context.mounted) return;
      _close(context);
    } catch (e) {
      if (!context.mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final fg = callForeground(context);
    return BlocConsumer<IncomingCallCubit, IncomingCallState>(
      listenWhen: (a, b) => !a.closed && b.closed,
      listener: (ctx, s) => _close(ctx),
      builder: (context, s) {
        final call = s.call;
        final busy = s.action != IncomingAction.none;
        return PopScope(
          canPop: s.closed || busy,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !busy) _decline(context);
          },
          child: Scaffold(
            backgroundColor: c.deep,
            body: SafeArea(
              child: call == null
                  ? Center(
                      child: Semantics(
                        label: tr('Loading'),
                        child: CircularProgressIndicator(color: fg),
                      ),
                    )
                  : Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      call.isVideo ? tr('Incoming video call') : tr('Incoming voice call'),
                                      style: TextStyle(color: fg, fontSize: OLType.body, fontFamily: OLType.sans),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  CallAvatar(name: call.callerName, url: call.callerAvatar),
                                  const SizedBox(height: 12),
                                  Text(call.callerName,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontFamily: OLType.serif, fontWeight: FontWeight.w600, fontSize: OLType.h1, color: fg)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              CallControlButton(
                                icon: OLIcons.endCall,
                                label: tr('Decline'),
                                size: 64,
                                loading: s.action == IncomingAction.declining,
                                onPressed: busy ? null : () => _decline(context),
                              ),
                              CallControlButton(
                                icon: call.isVideo ? OLIcons.videoCall : OLIcons.phone,
                                label: tr('Accept'),
                                size: 64,
                                gold: true,
                                loading: s.action == IncomingAction.accepting,
                                onPressed: busy ? null : () => _accept(context),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}
