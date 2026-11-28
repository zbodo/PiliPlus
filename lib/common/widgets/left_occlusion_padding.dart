import 'dart:math' as math;

import 'package:PiliPlus/utils/ios/reserved_regions.dart';
import 'package:flutter/widgets.dart';

/// Insets a control row when it intersects an active occlusion on the left.
/// [origin] uses the same logical coordinates as [ReservedRegions.regions].
class LeftOcclusionPadding extends StatelessWidget {
  const LeftOcclusionPadding({
    super.key,
    required this.origin,
    required this.height,
    required this.child,
  });

  final Offset origin;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final stripRight = MediaQuery.viewPaddingOf(context).left;
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounds = origin & Size(constraints.maxWidth, height);
        return ValueListenableBuilder<List<Rect>>(
          valueListenable: ReservedRegions.regions,
          child: child,
          builder: (context, regions, child) {
            var left = 0.0;
            for (final region in regions) {
              if (region.left < stripRight && region.overlaps(bounds)) {
                left = math.max(left, region.right - bounds.left);
              }
            }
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
