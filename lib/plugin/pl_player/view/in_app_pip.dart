import 'dart:async' show scheduleMicrotask;
import 'dart:math' show min;

import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/utils/ios/pip_helper.dart';
import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';

class InAppPipHost extends StatefulWidget {
  const InAppPipHost({super.key, required this.child});

  final Widget child;

  @override
  State<InAppPipHost> createState() => _InAppPipHostState();
}

class _InAppPipHostState extends State<InAppPipHost>
    with WidgetsBindingObserver {
  final _changes = Listenable.merge([
    PlPlayerController.inAppPip,
    IOSPipHelper.active,
  ]);
  PlPlayerController? _pausedForBackground;

  @override
  void initState() {
    super.initState();
    _changes.addListener(_refresh);
    WidgetsBinding.instance.addObserver(this);
  }

  void _refresh() {
    if (_pausedForBackground != PlPlayerController.inAppPip.value) {
      _pausedForBackground = null;
    }
    // Route disposal can release the session during a descendant's build.
    scheduleMicrotask(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final player = PlPlayerController.inAppPip.value;
    if (player == null) return;
    if (state == .resumed) {
      if (identical(_pausedForBackground, player)) {
        _pausedForBackground = null;
        player.play();
      }
      return;
    }
    if ((state == .paused || state == .detached) &&
        !IOSPipHelper.isActiveFor(player) &&
        !player.continuePlayInBackground.value &&
        player.videoPlayerController?.state.playing == true) {
      _pausedForBackground = player;
      player.pause();
    }
  }

  @override
  void dispose() {
    _changes.removeListener(_refresh);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = PlPlayerController.inAppPip.value;
    final video = player?.videoController;
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.viewPaddingOf(context);
    final width = min(240.0, (size.width - padding.horizontal) * 0.48);
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (player != null &&
            video != null &&
            !IOSPipHelper.isActiveFor(player))
          Positioned(
            right: padding.right + 12,
            bottom: padding.bottom + 72,
            width: width,
            child: Material(
              color: Colors.black,
              elevation: 6,
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FittedBox(
                      fit: BoxFit.contain,
                      child: SimpleVideo(
                        key: ObjectKey(video),
                        controller: video,
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: StreamBuilder<bool>(
                        stream: video.player.stream.playing,
                        initialData: video.player.state.playing,
                        builder: (context, snapshot) {
                          final playing = snapshot.data ?? false;
                          return _PipButton(
                            tooltip: playing ? '暂停' : '播放',
                            icon: playing ? Icons.pause : Icons.play_arrow,
                            onPressed: playing ? player.pause : player.play,
                          );
                        },
                      ),
                    ),
                    const Align(
                      alignment: Alignment.topRight,
                      child: _PipButton(
                        tooltip: '关闭小窗',
                        icon: Icons.close,
                        onPressed: PlPlayerController.dismissInAppPip,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PipButton extends StatelessWidget {
  const _PipButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    icon: Icon(
      icon,
      color: Colors.white,
      shadows: const [Shadow(blurRadius: 6)],
    ),
    onPressed: onPressed,
  );
}
