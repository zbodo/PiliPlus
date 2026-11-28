import 'dart:math' as math;

import 'package:PiliPlus/common/widgets/player_bar.dart';
import 'package:PiliPlus/utils/ios/reserved_regions.dart';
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

    final stripRight = MediaQuery.viewPaddingOf(context).left;
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounds = barOrigin & Size(constraints.maxWidth, buttonHeight);
        return ValueListenableBuilder<List<Rect>>(
          valueListenable: ReservedRegions.regions,
          child: bar,
          builder: (context, regions, child) {
            var left = 0.0;
            for (final region in regions) {
              if (region.left < stripRight && region.overlaps(bounds)) {
                left = math.max(left, region.right - bounds.left);
              }
            }
            // Reserve space before PlayerBar scales its buttons to fit.
            return Padding(
              padding: EdgeInsets.only(left: math.min(left, bounds.width)),
              child: child,
            );
          },
        );
      },
    );
  }
}
