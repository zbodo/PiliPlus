import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter/services.dart' show MethodChannel;

/// iPhone Duo（iOS 27.1+）的屏下摄像头等被系统占用的区域，
/// 由 `ios/Runner/ReservedRegionsPlugin.swift` 提供。其他设备返回空。
///
/// Flutter 的 `MediaQuery.displayFeatures` 在 iOS 上目前不会填充（flutter#193025
/// 未合并），合并后可以改用它并删掉这个通道。
abstract final class ReservedRegions {
  static const _channel = MethodChannel(
    'com.example.piliplus/reserved_regions',
  );

  /// 返回 Flutter 逻辑像素坐标下的摄像头区域，[scale] 为应用的 uiScale。
  static Future<List<Rect>> occlusions({double scale = 1.0}) async {
    try {
      final list = await _channel.invokeListMethod<List<Object?>>('occlusions');
      if (list == null) return const [];
      return [
        for (final r in list)
          if (r.length == 4)
            Rect.fromLTRB(
              (r[0]! as num).toDouble() / scale,
              (r[1]! as num).toDouble() / scale,
              (r[2]! as num).toDouble() / scale,
              (r[3]! as num).toDouble() / scale,
            ),
      ];
    } catch (e) {
      if (kDebugMode) debugPrint('ReservedRegions.occlusions: $e');
      return const [];
    }
  }
}
