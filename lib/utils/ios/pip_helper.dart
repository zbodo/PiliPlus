import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, kDebugMode, debugPrint;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

/// Picture-in-Picture on iOS, implemented in `ios/Runner/PipPlugin.swift`.
abstract final class IOSPipHelper {
  static const _channel = MethodChannel('com.example.piliplus/pip');

  static bool isAvailable = false;

  static final _active = ValueNotifier(false);
  static ValueListenable<bool> get active => _active;
  static PlPlayerController? _owner;
  static bool _autoEnter = false;

  static bool isActiveFor(PlPlayerController player) =>
      identical(_owner, player) && _active.value;

  static PlPlayerController? get owner => _owner;

  static bool needsUpdate(PlPlayerController player) =>
      identical(_owner, player) && (_active.value || _autoEnter);

  static Future<void> init() async {
    _channel.setMethodCallHandler(_onMethodCall);
    try {
      isAvailable = await _channel.invokeMethod<bool>('isAvailable') ?? false;
    } catch (e) {
      if (kDebugMode) debugPrint('IOSPipHelper init: $e');
    }
  }

  static Future<void> _onMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onRestore':
        PlPlayerController.restoreInAppPip();
      case 'onStateChanged':
        final args = call.arguments as Map;
        _active.value = _owner != null && args['active'] as bool;
        final isResumed =
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
        if (args['error'] != null && isResumed) {
          SmartDialog.showToast('画中画启动失败');
        }
        if (args['closed'] == true) {
          if (isResumed) {
            // Foreground PiP: the user closed the system PiP window. Finish
            // the retained playback session so it doesn't keep playing while
            // no PiP (and no overlay) is visible.
            PlPlayerController.dismissInAppPip();
          } else if (_owner case final ctr?
              when !ctr.continuePlayInBackground.value &&
                  ctr.playerStatus.isPlaying) {
            // Closing the PiP window in background stops playback, as on
            // Android.
            ctr.pause();
          }
        }
      case 'setPlaying':
        debugPrint('[PIPDBG] native setPlaying=${call.arguments}');
        if (call.arguments as bool) {
          _owner?.play();
        } else if (_owner case final ctr? when ctr.playerStatus.isPlaying) {
          ctr.pause();
        }
      case 'skip':
        if (_owner case final ctr?) {
          ctr.seekTo(
            Duration(
              milliseconds:
                  ctr.positionInMilliseconds + (call.arguments as int),
            ),
          );
        }
    }
  }

  /// Enters PiP, or arms entering it automatically when the app goes to
  /// background if [autoEnter] is `true`.
  static void enter(
    PlPlayerController owner,
    int textureId, {
    required int? width,
    required int? height,
    required bool autoEnter,
    required bool foreground,
    required Map<String, Object> state,
  }) {
    if (!identical(_owner, owner)) {
      if (_owner case final previous?) dispose(previous);
      _owner = owner;
    }
    if (autoEnter) _autoEnter = true;
    _channel.invokeMethod('enter', {
      'textureId': textureId,
      'width': ?width,
      'height': ?height,
      'autoEnter': autoEnter,
      'foreground': foreground,
      ...state,
    });
  }

  static void update(Map<String, Object> state) {
    _channel.invokeMethod('update', state);
  }

  static void disableAutoEnter(PlPlayerController owner) {
    if (identical(_owner, owner) && _autoEnter) {
      _autoEnter = false;
      _channel.invokeMethod('disableAutoEnter');
    }
  }

  static void dispose(PlPlayerController owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    _autoEnter = false;
    _active.value = false;
    _channel.invokeMethod('dispose');
  }
}
