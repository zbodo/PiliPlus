import 'dart:io';

import 'package:PiliPlus/models/common/dynamic/up_panel_position.dart';
import 'package:PiliPlus/models/dynamics/up.dart';
import 'package:PiliPlus/pages/dynamics/controller.dart';
import 'package:PiliPlus/pages/dynamics/widgets/up_panel.dart';
import 'package:PiliPlus/services/account_service.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

class _PanelController implements DynamicsController {
  _PanelController(this.upPanelPosition);

  @override
  final accountService = AccountService();

  @override
  final scrollController = ScrollController();

  @override
  final UpPanelPosition upPanelPosition;

  @override
  int get currentMid => -1;

  @override
  bool showLiveUp = false;

  int loadMoreRequests = 0;

  @override
  Future<void> onLoadMore() async {
    loadMoreRequests++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('piliplus-up-panel-test-');
    Hive.init(tempDir.path);
    GStorage.setting = await Hive.openBox('setting');
    await GStorage.setting.put(SettingBoxKey.smallCardWidth, 200.0);
  });

  tearDownAll(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Future<_PanelController> pumpPanel(
    WidgetTester tester, {
    required double width,
    int liveCount = 12,
    UpPanelPosition position = UpPanelPosition.top,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 300);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final controller = _PanelController(position);
    addTearDown(controller.scrollController.dispose);
    final data = FollowUpModel.fromUpList(null)
      ..liveUsers = LiveUsers(
        count: liveCount,
        items: List.generate(
          liveCount,
          (index) => LiveUserItem.fromJson({
            'mid': index + 100,
            'uname': 'Live streamer $index',
          }),
        ),
      )
      ..upList = List.generate(
        12,
        (index) => UpItem(mid: index + 200, uname: 'UP $index'),
      );

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: position == UpPanelPosition.top ? 76 : double.infinity,
              width: position == UpPanelPosition.top ? double.infinity : 64,
              child: UpPanel(upData: data, dynamicsController: controller),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('wide panels scroll independently and only the UP list pages', (
    tester,
  ) async {
    final controller = await pumpPanel(tester, width: 600);
    final scrollables = find.byType(Scrollable);
    expect(scrollables, findsNWidgets(2));

    final liveList = scrollables.first;
    final upList = scrollables.last;
    final livePosition = tester.state<ScrollableState>(liveList).position;
    final liveButton = find.textContaining('Live(12)');
    final entrance = tester.getTopLeft(liveButton);
    expect(tester.getTopLeft(upList).dx, 200);

    await tester.drag(liveList, const Offset(-1000, 0));
    await tester.pumpAndSettle();
    expect(livePosition.pixels, greaterThan(0));
    expect(livePosition.extentAfter, lessThan(300));
    expect(controller.scrollController.offset, 0);
    expect(controller.loadMoreRequests, 0);
    expect(tester.getTopLeft(liveButton), entrance);

    final liveOffset = livePosition.pixels;
    await tester.drag(upList, const Offset(-650, 0));
    await tester.pumpAndSettle();
    expect(controller.scrollController.offset, greaterThan(0));
    expect(controller.loadMoreRequests, greaterThan(0));
    expect(livePosition.pixels, liveOffset);

    await tester.tap(liveButton);
    await tester.pumpAndSettle();
    expect(scrollables, findsOneWidget);
    expect(liveButton, findsOneWidget);
    expect(tester.getTopLeft(scrollables).dx, lessThan(200));

    await tester.tap(liveButton);
    await tester.pumpAndSettle();
    expect(scrollables, findsNWidgets(2));
    expect(tester.getTopLeft(scrollables.last).dx, 200);
  });

  testWidgets('a window exactly twice the configured width keeps one panel', (
    tester,
  ) async {
    await pumpPanel(tester, width: 400);
    final scrollables = find.byType(Scrollable);
    expect(scrollables, findsOneWidget);
    expect(find.textContaining('Live streamer 0'), findsNothing);

    await tester.tap(find.textContaining('Live(12)'));
    await tester.pumpAndSettle();
    expect(scrollables, findsOneWidget);
    expect(find.textContaining('Live streamer 0'), findsOneWidget);

    tester.view.physicalSize = const Size(401, 300);
    await tester.pumpAndSettle();
    expect(scrollables, findsNWidgets(2));
  });

  testWidgets('a wide panel keeps the live entrance when nobody is live', (
    tester,
  ) async {
    await pumpPanel(tester, width: 600, liveCount: 0);
    expect(find.textContaining('Live(0)'), findsOneWidget);
    expect(find.byType(Scrollable), findsOneWidget);
    expect(tester.getTopLeft(find.byType(Scrollable)).dx, lessThan(200));
  });

  testWidgets('side placement keeps a single vertical list in a wide window', (
    tester,
  ) async {
    await pumpPanel(tester, width: 600, position: UpPanelPosition.leftFixed);
    final scrollable = find.byType(Scrollable);
    expect(scrollable, findsOneWidget);
    expect(
      tester.widget<Scrollable>(scrollable).axisDirection,
      AxisDirection.down,
    );

    await tester.tap(find.textContaining('Live(12)'));
    await tester.pumpAndSettle();
    expect(scrollable, findsOneWidget);
    expect(find.text('Live streamer 0'), findsOneWidget);
  });
}
