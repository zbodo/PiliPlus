import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

class LiveCaptionBridge {
  static const String _name = 'com.example.piliplus/live_caption';
  static const MethodChannel _channel = MethodChannel(_name);
  static const EventChannel _events = EventChannel('$_name/events');

  static bool get isSupported => Platform.isIOS;

  static Future<void> start({required String locale}) =>
      _channel.invokeMethod<void>('start', {'locale': locale});

  static Future<void> stop() => _channel.invokeMethod<void>('stop');

  static Stream<Map<dynamic, dynamic>> get events => _events
      .receiveBroadcastStream()
      .where((event) => event is Map)
      .cast<Map<dynamic, dynamic>>();
}
