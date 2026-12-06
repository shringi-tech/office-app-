import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../data/models/models.dart';
import '../l10n/l10n.dart';
import '../theme/tokens.dart';
import 'ol_widgets.dart';

/// Shows a post, announcement or poll image, or plays a video (FD-03).
/// Missing or failed media falls back to the hatch placeholder.
class OLMediaView extends StatelessWidget {
  final MediaType type;
  final String url;
  final double height;
  const OLMediaView({super.key, required this.type, required this.url, this.height = 220});

  @override
  Widget build(BuildContext context) {
    if (type == MediaType.none) return const SizedBox.shrink();
    if (url.isEmpty) return OLHatch(height: height, label: type == MediaType.video ? 'Video' : 'Image');
    if (type == MediaType.video) return OLVideoPlayer(url: url, height: height);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Semantics(
        image: true,
        label: tr('Attached image'),
        child: Image.network(
          url,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          loadingBuilder: (c, child, p) => p == null ? child : OLHatch(height: height, label: 'Loading'),
          errorBuilder: (_, _, _) => OLHatch(height: height, label: 'Image unavailable'),
        ),
      ),
    );
  }
}

/// Network video with play, pause and a progress bar.
class OLVideoPlayer extends StatefulWidget {
  final String url;
  final double height;
  const OLVideoPlayer({super.key, required this.url, this.height = 220});
  @override
  State<OLVideoPlayer> createState() => _OLVideoPlayerState();
}

class _OLVideoPlayerState extends State<OLVideoPlayer> {
  VideoPlayerController? _ctrl;
  bool _failed = false;
  bool _started = false;

  Future<void> _start() async {
    setState(() => _started = true);
    try {
      final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      _ctrl = c;
      await c.initialize();
      await c.play();
      c.addListener(() {
        if (mounted) setState(() {});
      });
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    if (_failed) return OLHatch(height: widget.height, label: 'Video unavailable');
    final ctrl = _ctrl;
    if (!_started || ctrl == null || !ctrl.value.isInitialized) {
      return Stack(
        alignment: Alignment.center,
        children: [
          OLHatch(height: widget.height, label: _started ? 'Loading' : 'Video'),
          if (!_started)
            Material(
              color: c.action,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(2))),
              child: IconButton(
                icon: Icon(OLIcons.play, color: c.onAction),
                tooltip: tr('Play video'),
                onPressed: _start,
              ),
            ),
        ],
      );
    }
    final playing = ctrl.value.isPlaying;
    return Container(
      decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: widget.height,
            width: double.infinity,
            child: ColoredBox(
              color: Colors.black,
              child: Center(child: AspectRatio(aspectRatio: ctrl.value.aspectRatio, child: VideoPlayer(ctrl))),
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: Icon(playing ? OLIcons.pause : OLIcons.play),
                tooltip: playing ? tr('Pause') : tr('Play'),
                onPressed: () => playing ? ctrl.pause() : ctrl.play(),
              ),
              Expanded(
                child: VideoProgressIndicator(
                  ctrl,
                  allowScrubbing: true,
                  colors: VideoProgressColors(playedColor: c.brand, bufferedColor: c.line, backgroundColor: c.tint),
                ),
              ),
              const SizedBox(width: 16),
            ],
          ),
        ],
      ),
    );
  }
}
