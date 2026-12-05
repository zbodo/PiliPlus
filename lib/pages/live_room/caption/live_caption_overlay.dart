import 'package:PiliPlus/pages/live_room/caption/live_caption_controller.dart';
import 'package:PiliPlus/pages/live_room/caption/live_caption_state.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:media_kit_video/media_kit_video.dart'
    show SubtitleViewConfiguration;

String tailLines(
  String text,
  TextStyle style,
  double maxWidth,
  int maxLines,
) {
  if (text.isEmpty || maxWidth <= 0) return text;
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);
  final metrics = painter.computeLineMetrics();
  if (metrics.length <= maxLines) {
    painter.dispose();
    return text;
  }
  final line = metrics[metrics.length - maxLines];
  final offset = painter
      .getPositionForOffset(Offset(0, line.baseline - line.ascent + 1))
      .offset;
  painter.dispose();
  return text.substring(offset.clamp(0, text.length)).trimLeft();
}

class LiveCaptionOverlay extends StatelessWidget {
  const LiveCaptionOverlay({
    super.key,
    required this.controller,
    required this.plPlayerController,
  });

  final LiveCaptionController controller;
  final PlPlayerController plPlayerController;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Obx(() {
        controller.revision.value;
        if (!controller.enabled.value) return const SizedBox.shrink();
        final lines = controller.state.lines;
        if (lines.isEmpty) return const SizedBox.shrink();
        final config = plPlayerController.subtitleConfig.value;
        final streams = captionStreams(lines, controller.mode);
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth - config.padding.horizontal;
            final texts = [
              for (final stream in streams)
                tailLines(stream, config.style, width, 2),
            ];
            return Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: config.padding,
                child: _CaptionText(texts: texts, config: config),
              ),
            );
          },
        );
      }),
    );
  }
}

class _CaptionText extends StatelessWidget {
  const _CaptionText({required this.texts, required this.config});

  final List<String> texts;
  final SubtitleViewConfiguration config;

  @override
  Widget build(BuildContext context) {
    final text = texts.join('\n');
    final stroke = config.strokeStyle;
    return Stack(
      children: [
        if (stroke != null)
          Text(text, style: stroke, textAlign: config.textAlign),
        Text(text, style: config.style, textAlign: config.textAlign),
      ],
    );
  }
}
