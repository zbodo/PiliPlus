import 'dart:math' as math;

import 'package:PiliPlus/plugin/pl_player/models/bottom_progress_behavior.dart';
import 'package:PiliPlus/utils/ios/reserved_regions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class PersistentProgressBarPosition extends StatelessWidget {
  const PersistentProgressBarPosition({
    super.key,
    required this.isFullScreen,
    required this.removeSafeArea,
    required this.behavior,
    required this.uiScale,
    required this.child,
  });

  final bool isFullScreen;
  final bool removeSafeArea;
  final BtmProgressBehavior behavior;
  final double uiScale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final padding = isFullScreen && !removeSafeArea
        ? MediaQuery.viewPaddingOf(context)
        : EdgeInsets.zero;
    Widget position(EdgeInsets radii, Widget child) => Positioned(
      bottom: -2.2,
      // The track reaches the bottom edge. Clear the full corner radius,
      // sharing the inset with any existing safe-area padding.
      left: math.max(padding.left, radii.left / uiScale),
      right: math.max(padding.right, radii.right / uiScale),
      child: child,
    );

    if (!isFullScreen ||
        !behavior.isPersistentInFullscreen ||
        defaultTargetPlatform != TargetPlatform.iOS) {
      return position(EdgeInsets.zero, child);
    }
    return ValueListenableBuilder<EdgeInsets>(
      valueListenable: ReservedRegions.bottomCornerRadii,
      child: child,
      builder: (context, radii, child) => position(radii, child!),
    );
  }
}
