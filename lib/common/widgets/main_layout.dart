// ignore_for_file: prefer_initializing_formals

import 'package:PiliPlus/common/widgets/slotted_layout_helper.dart';

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart' show ChildLayoutHelper;
import 'package:material_ui/material_ui.dart';

enum MainType { sideBar, bottomNav, body }

class MainLayout
    extends SlottedMultiChildRenderObjectWidget<MainType, RenderBox> {
  const MainLayout({
    super.key,
    required this.sideBar,
    required this.bottomNav,
    required this.body,
    this.dockBottomNavRight = false,
    this.rightInset = 0.0,
    this.dockBottomInset = 0.0,
    this.avoidRects = const [],
  });

  final Widget? sideBar;
  final Widget? bottomNav;
  final Widget body;

  /// 为 true 时，[bottomNav] 不再水平居中贴底，而是放在右侧宽 [rightInset] 的
  /// 区域内（水平居中、贴底）。用于 iPhone Duo：系统控件占据右侧安全区，
  /// 其下方的空位留给导航栏。有无 [sideBar] 都生效。
  final bool dockBottomNavRight;
  final double rightInset;

  /// 停靠时导航栏离底边的距离（原来悬浮栏自己带的下边距）。
  final double dockBottomInset;

  /// 停靠时导航栏要避开的区域（如 iPhone Duo 的屏下摄像头），
  /// 坐标与本组件同一坐标系。与导航栏重叠时导航栏整体上移。
  final List<Rect> avoidRects;

  @override
  Iterable<MainType> get slots => MainType.values;

  @override
  Widget? childForSlot(slot) => switch (slot) {
    .sideBar => sideBar,
    .bottomNav => bottomNav,
    .body => body,
  };

  @override
  SlottedContainerRenderObjectMixin<MainType, RenderBox> createRenderObject(
    BuildContext context,
  ) {
    return _RenderMainLayout(
      dockBottomNavRight: dockBottomNavRight,
      rightInset: rightInset,
      dockBottomInset: dockBottomInset,
      avoidRects: avoidRects,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderMainLayout)
      ..dockBottomNavRight = dockBottomNavRight
      ..rightInset = rightInset
      ..dockBottomInset = dockBottomInset
      ..avoidRects = avoidRects;
  }
}

class _RenderMainLayout extends RenderBox
    with
        SlottedContainerRenderObjectMixin<MainType, RenderBox>,
        SlottedLayoutMixin {
  _RenderMainLayout({
    required bool dockBottomNavRight,
    required double rightInset,
    required double dockBottomInset,
    required List<Rect> avoidRects,
  }) : _dockBottomNavRight = dockBottomNavRight,
       _rightInset = rightInset,
       _dockBottomInset = dockBottomInset,
       _avoidRects = avoidRects;

  double _dockBottomInset;
  set dockBottomInset(double value) {
    if (_dockBottomInset == value) return;
    _dockBottomInset = value;
    markNeedsLayout();
  }

  List<Rect> _avoidRects;
  set avoidRects(List<Rect> value) {
    if (listEquals(_avoidRects, value)) return;
    _avoidRects = value;
    markNeedsLayout();
  }

  bool _dockBottomNavRight;
  set dockBottomNavRight(bool value) {
    if (_dockBottomNavRight == value) return;
    _dockBottomNavRight = value;
    markNeedsLayout();
  }

  double _rightInset;
  set rightInset(double value) {
    if (_rightInset == value) return;
    _rightInset = value;
    markNeedsLayout();
  }

  RenderBox? get sideBar => childForSlot(.sideBar);
  RenderBox? get bottomNav => childForSlot(.bottomNav);
  RenderBox get body => childForSlot(.body)!;

  @override
  Iterable<MainType> get slots => MainType.values;

  @override
  void performLayout() {
    final constraints = this.constraints;
    size = constraints.biggest;

    final Offset bodyOffset;
    final BoxConstraints bodyConstraints;

    final bottomNav = this.bottomNav;
    final dock = _dockBottomNavRight && bottomNav != null;
    if (dock) {
      final navSize = ChildLayoutHelper.layoutChild(
        bottomNav,
        constraints.loosen(),
      );
      final x =
          constraints.maxWidth -
          _rightInset +
          (_rightInset - navSize.width) / 2;
      var y = constraints.maxHeight - _dockBottomInset - navSize.height;
      // 避让：与下半屏的区域重叠就把导航栏顶到该区域上方。
      // 多个区域时多扫几轮，保证上移后不会又压到另一个。
      const gap = 8.0;
      for (var i = 0; i <= _avoidRects.length; i++) {
        var moved = false;
        for (final r in _avoidRects) {
          if (r.center.dy <= constraints.maxHeight / 2) continue;
          final nav = Rect.fromLTWH(x, y, navSize.width, navSize.height);
          if (nav.overlaps(r.inflate(gap))) {
            y = math.max(0.0, r.top - gap - navSize.height);
            moved = true;
          }
        }
        if (!moved) break;
      }
      setOffset(bottomNav, Offset(x, y));
    }

    final sideBar = this.sideBar;
    if (sideBar != null) {
      final sideBarWidth = ChildLayoutHelper.layoutChild(
        sideBar,
        BoxConstraints.tightFor(height: constraints.maxHeight),
      ).width;
      setOffset(sideBar, .zero);

      bodyOffset = Offset(sideBarWidth, 0);
      bodyConstraints = BoxConstraints.tightFor(
        width: constraints.maxWidth - sideBarWidth,
        height: constraints.maxHeight,
      );
    } else {
      if (bottomNav != null && !dock) {
        final bottomNavSize = ChildLayoutHelper.layoutChild(
          bottomNav,
          constraints.loosen(),
        );
        setOffset(
          bottomNav,
          Offset(
            (constraints.maxWidth - bottomNavSize.width) / 2,
            constraints.maxHeight - bottomNavSize.height,
          ),
        );
      }

      bodyOffset = .zero;
      bodyConstraints = BoxConstraints.tightFor(
        width: constraints.maxWidth,
        height: constraints.maxHeight,
      );
    }

    final body = this.body..layout(bodyConstraints);
    setOffset(body, bodyOffset);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    void doPaint(RenderBox? child) {
      if (child != null) {
        context.paintChild(child, getOffset(child) + offset);
      }
    }

    doPaint(sideBar);
    doPaint(body);
    doPaint(bottomNav);
  }
}
