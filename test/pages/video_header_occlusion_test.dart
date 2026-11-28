import 'package:PiliPlus/common/widgets/left_occlusion_padding.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/pages/video/widgets/player_header_bar.dart';
import 'package:PiliPlus/utils/ios/reserved_regions.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const leftKey = ValueKey('left');
const rightKey = ValueKey('right');

Widget header({
  required Offset? origin,
  double strip = 84,
  double width = 398,
  double rightWidth = 336,
}) {
  return MediaQuery(
    data: MediaQueryData(viewPadding: EdgeInsets.only(left: strip)),
    child: Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: EdgeInsets.only(left: origin?.dx ?? 0, top: origin?.dy ?? 0),
        child: SizedBox(
          width: width,
          child: PlayerHeaderBar(
            barOrigin: origin,
            left: const SizedBox(key: leftKey, width: 84, height: 34),
            right: SizedBox(key: rightKey, width: rightWidth, height: 34),
          ),
        ),
      ),
    ),
  );
}

void main() {
  tearDown(() => ReservedRegions.regions.value = const []);

  testWidgets(
    'active upper left region clears scaled buttons and updates live',
    (
      tester,
    ) async {
      ReservedRegions.regions.value = const [Rect.fromLTRB(0, 0, 84, 82)];
      await tester.pumpWidget(header(origin: const Offset(0, 11)));
      expect(tester.getTopLeft(find.byKey(leftKey)).dx, 84);
      expect(tester.getTopRight(find.byKey(rightKey)).dx, closeTo(398, 0.001));

      ReservedRegions.regions.value = const [Rect.fromLTRB(0, 0, 105, 64)];
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(leftKey)).dx, 105);

      ReservedRegions.regions.value = const [Rect.fromLTRB(0, 65, 84, 150)];
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(leftKey)).dx, 0);

      ReservedRegions.regions.value = const [];
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(leftKey)).dx, 0);
    },
  );

  testWidgets('uses the bar origin and already scaled region coordinates', (
    tester,
  ) async {
    ReservedRegions.regions.value = const [Rect.fromLTRB(0, 0, 56, 54.6667)];
    await tester.pumpWidget(
      header(
        origin: const Offset(22, 21),
        strip: 56,
        width: 220,
        rightWidth: 48,
      ),
    );
    expect(tester.getTopLeft(find.byKey(leftKey)).dx, 56);
    expect(tester.getTopRight(find.byKey(rightKey)).dx, 242);

    await tester.pumpWidget(header(origin: const Offset(100, 21), strip: 56));
    expect(tester.getTopLeft(find.byKey(leftKey)).dx, 100);

    await tester.pumpWidget(header(origin: const Offset(0, 55), strip: 56));
    expect(tester.getTopLeft(find.byKey(leftKey)).dx, 0);
  });

  testWidgets('moves toolbar and player controls without insetting the body', (
    tester,
  ) async {
    const playerKey = ValueKey('player');
    ReservedRegions.regions.value = const [Rect.fromLTRB(0, 0, 84, 82)];
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(viewPadding: EdgeInsets.only(left: 84)),
        child: ScaffoldLayout(
          fab: null,
          appBar: LeftOcclusionPadding(
            origin: Offset.zero,
            height: 56,
            child: SizedBox(key: leftKey, height: 56),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LeftOcclusionPadding(
                origin: Offset(0, 56),
                height: 30,
                child: SizedBox(key: rightKey, height: 30),
              ),
              Expanded(child: SizedBox(key: playerKey)),
            ],
          ),
        ),
      ),
    );
    expect(tester.getTopLeft(find.byKey(leftKey)), const Offset(84, 0));
    expect(tester.getTopLeft(find.byKey(rightKey)), const Offset(84, 56));
    expect(tester.getTopLeft(find.byKey(playerKey)).dx, 0);

    ReservedRegions.regions.value = const [Rect.fromLTRB(0, 0, 96, 50)];
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(leftKey)).dx, 96);
    expect(tester.getTopLeft(find.byKey(rightKey)).dx, 0);
    expect(tester.getTopLeft(find.byKey(playerKey)).dx, 0);
  });

  testWidgets('ignores unrelated right-side regions and an absent origin', (
    tester,
  ) async {
    ReservedRegions.regions.value = const [Rect.fromLTRB(105, 0, 140, 82)];
    await tester.pumpWidget(header(origin: const Offset(0, 11)));
    expect(tester.getTopLeft(find.byKey(leftKey)).dx, 0);

    ReservedRegions.regions.value = const [Rect.fromLTRB(0, 0, 84, 82)];
    await tester.pumpWidget(header(origin: null));
    expect(tester.getTopLeft(find.byKey(leftKey)).dx, 0);
  });
}
