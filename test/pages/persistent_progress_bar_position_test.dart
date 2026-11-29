import 'package:PiliPlus/plugin/pl_player/models/bottom_progress_behavior.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/persistent_progress_bar_position.dart';
import 'package:PiliPlus/utils/ios/reserved_regions.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _track = ValueKey('track');

Widget _player({
  bool fullscreen = true,
  bool removeSafeArea = false,
  BtmProgressBehavior behavior = .alwaysShow,
  Size size = const Size(400, 300),
  EdgeInsets viewPadding = const EdgeInsets.only(left: 8, right: 35),
  double scale = 2,
}) => MediaQuery(
  data: MediaQueryData(viewPadding: viewPadding),
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox.fromSize(
      size: size,
      child: Stack(
        alignment: Alignment.topLeft,
        children: [
          PersistentProgressBarPosition(
            isFullScreen: fullscreen,
            removeSafeArea: removeSafeArea,
            behavior: behavior,
            uiScale: scale,
            child: const SizedBox(key: _track, height: 5),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  tearDown(() => ReservedRegions.bottomCornerRadii.value = EdgeInsets.zero);

  testWidgets('fullscreen track updates each endpoint in scaled layout', (
    tester,
  ) async {
    ReservedRegions.bottomCornerRadii.value = const EdgeInsets.only(
      left: 40,
      right: 60,
    );
    await tester.pumpWidget(_player());
    final track = find.byKey(_track);
    expect(tester.getRect(track), const Rect.fromLTRB(20, 297.2, 365, 302.2));

    ReservedRegions.bottomCornerRadii.value = const EdgeInsets.only(
      left: 12,
      right: 90,
    );
    await tester.pump();
    expect(tester.getRect(track), const Rect.fromLTRB(8, 297.2, 355, 302.2));

    await tester.pumpWidget(
      _player(
        behavior: .onlyShowFullScreen,
        size: const Size(300, 400),
        viewPadding: EdgeInsets.zero,
      ),
    );
    expect(tester.getRect(track), const Rect.fromLTRB(6, 397.2, 255, 402.2));
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('removeSafeArea keeps just the corner avoidance', (tester) async {
    ReservedRegions.bottomCornerRadii.value = const EdgeInsets.only(
      left: 40,
      right: 60,
    );
    await tester.pumpWidget(_player(removeSafeArea: true));
    final track = find.byKey(_track);
    expect(tester.getTopLeft(track).dx, 20);
    expect(tester.getTopRight(track).dx, 370);
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('embedded and seek-only tracks keep their previous insets', (
    tester,
  ) async {
    ReservedRegions.bottomCornerRadii.value = const EdgeInsets.only(
      left: 80,
      right: 100,
    );
    final track = find.byKey(_track);
    await tester.pumpWidget(_player(fullscreen: false));
    expect(tester.getTopLeft(track).dx, 0);
    expect(tester.getTopRight(track).dx, 400);

    for (final behavior in [
      BtmProgressBehavior.alwaysHide,
      BtmProgressBehavior.onlyHideFullScreen,
    ]) {
      await tester.pumpWidget(_player(behavior: behavior));
      expect(tester.getTopLeft(track).dx, 8);
      expect(tester.getTopRight(track).dx, 365);
    }
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('non-iOS fullscreen keeps its previous insets', (tester) async {
    ReservedRegions.bottomCornerRadii.value = const EdgeInsets.only(
      left: 80,
      right: 100,
    );
    await tester.pumpWidget(_player());
    final track = find.byKey(_track);
    expect(tester.getTopLeft(track).dx, 8);
    expect(tester.getTopRight(track).dx, 365);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));
}
