import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';

abstract final class PlatformUtils {
  static bool _supportsLiquidGlass = false;

  static bool get supportsLiquidGlass => _supportsLiquidGlass;

  static Future<void> detectLiquidGlassSupport() async {
    if (!Platform.isIOS) return;
    try {
      final version = (await DeviceInfoPlugin().iosInfo).systemVersion;
      _supportsLiquidGlass =
          (int.tryParse(version.split('.').first) ?? 0) >= 26;
    } on PlatformException {
      _supportsLiquidGlass = false;
    } on MissingPluginException {
      _supportsLiquidGlass = false;
    }
  }

  @pragma("vm:platform-const")
  static final bool isMobile = Platform.isAndroid || Platform.isIOS;

  @pragma("vm:platform-const")
  static final bool isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  @pragma("vm:platform-const")
  static final bool isDarwin = Platform.isIOS || Platform.isMacOS;
}
