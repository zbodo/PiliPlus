import 'package:PiliPlus/common/widgets/left_occlusion_padding.dart';
import 'package:PiliPlus/common/widgets/player_bar.dart';
import 'package:flutter/widgets.dart';

/// Keeps video header controls clear of the active occlusions on the left.
class PlayerHeaderBar extends StatelessWidget {
  const PlayerHeaderBar({
    super.key,
    this.barOrigin,
    required this.left,
    required this.right,
    this.title,
  });

  static const buttonHeight = 34.0;

  final Offset? barOrigin;
  final Widget left;
  final Widget right;
  final Widget? title;

  @override
  Widget build(BuildContext context) {
    final bar = PlayerBar(left: left, right: right, title: title);
    final barOrigin = this.barOrigin;
    if (barOrigin == null) return bar;

    // Reserve space before PlayerBar scales its buttons to fit.
    return LeftOcclusionPadding(
      origin: barOrigin,
      height: buttonHeight,
      child: bar,
    );
  }
}
