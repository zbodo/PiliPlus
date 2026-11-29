import 'dart:io' show Platform;
import 'dart:ui' show Rect;

import 'package:flutter/painting.dart' show EdgeInsets;

import 'package:flutter/foundation.dart'
    show ValueNotifier, debugPrint, kDebugMode, listEquals;
import 'package:flutter/services.dart' show MethodCall, MethodChannel;

/// iPhone Duo（iOS 27.1+）上被系统占用（occlusion）的区域：屏下摄像头、
/// 状态栏/灵动岛等，由 `ios/Runner/ReservedRegionsPlugin.swift` 提供。其他设备恒为空。
///
/// 区域会随系统状态变化（例如实时活动展开后状态栏变大），所以不要缓存数值，
/// 监听 [regions] 即可：原生端按 Apple 文档的方式在区域变化时推送。
///
/// Flutter 的 `MediaQuery.displayFeatures` 在 iOS 上目前不会填充（flutter#193025
/// 未合并），合并后可以改用它并删掉这个通道。
abstract final class ReservedRegions {
  static const _channel = MethodChannel(
    'com.example.piliplus/reserved_regions',
  );

  /// 最新的 occlusion 区域，Flutter 逻辑像素（已除以 uiScale），frame 已含系统 margins。
  static final regions = ValueNotifier<List<Rect>>(const []);

  /// Bottom-left and bottom-right corner radii in UIKit points.
  static final bottomCornerRadii = ValueNotifier<EdgeInsets>(EdgeInsets.zero);

  static bool _started = false;
  static bool _observingCorners = false;
  static double _scale = 1.0;
  static List<List<double>> _raw = const [];

  /// 开始监听。可重复调用；[scale] 为应用当前的 uiScale。
  static Future<void> start({double scale = 1.0}) async {
    if (!Platform.isIOS) return;
    _setScale(scale);
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler(_onCall);
    try {
      await _channel.invokeMethod<bool>('observe');
      _apply(await _channel.invokeListMethod<List<Object?>>('occlusions'));
    } catch (e) {
      _started = false;
      if (kDebugMode) debugPrint('ReservedRegions.start: $e');
    }
  }

  static Future<void> observeBottomCornerRadii() async {
    if (!Platform.isIOS || _observingCorners) return;
    _observingCorners = true;
    _channel.setMethodCallHandler(_onCall);
    try {
      await _channel.invokeMethod<void>('observeBottomCornerRadii');
    } catch (e) {
      _observingCorners = false;
      if (kDebugMode) {
        debugPrint('ReservedRegions.observeBottomCornerRadii: $e');
      }
    }
  }

  /// 圆角适应后的安全区（含竖栏、状态栏、屏幕圆角避让等），
  /// 单位 Flutter 逻辑像素。每次调用都实时读取，因为屏幕方向变化会影响它。
  static Future<EdgeInsets> readCornerSafeArea({double scale = 1.0}) async {
    if (!Platform.isIOS) return EdgeInsets.zero;
    try {
      final c = await _channel.invokeListMethod<num>('cornerSafeArea');
      if (c == null || c.length != 4) return EdgeInsets.zero;
      return EdgeInsets.fromLTRB(
        c[1] / scale,
        c[0] / scale,
        c[3] / scale,
        c[2] / scale,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('ReservedRegions.readCornerSafeArea: $e');
      return EdgeInsets.zero;
    }
  }

  static void _setScale(double scale) {
    if (scale == _scale) return;
    _scale = scale;
    _publish();
  }

  static Future<void> _onCall(MethodCall call) async {
    if (call.method == 'changed') {
      _apply((call.arguments as List?)?.cast<List<Object?>>());
    } else if (call.arguments case [final num left, final num right]
        when call.method == 'bottomCornerRadiiChanged') {
      bottomCornerRadii.value = EdgeInsets.only(
        left: left.toDouble(),
        right: right.toDouble(),
      );
    }
  }

  static void _apply(List<List<Object?>>? list) {
    _raw = [
      for (final r in list ?? const <List<Object?>>[])
        if (r.length == 4) [for (final v in r) (v! as num).toDouble()],
    ];
    _publish();
  }

  static void _publish() {
    final next = [
      for (final r in _raw)
        Rect.fromLTRB(
          r[0] / _scale,
          r[1] / _scale,
          r[2] / _scale,
          r[3] / _scale,
        ),
    ];
    if (!listEquals(next, regions.value)) regions.value = next;
  }
}
