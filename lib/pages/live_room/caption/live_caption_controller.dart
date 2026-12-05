import 'dart:async';

import 'package:PiliPlus/pages/live_room/caption/caption_event.dart';
import 'package:PiliPlus/pages/live_room/caption/caption_translator.dart';
import 'package:PiliPlus/pages/live_room/caption/index_translate_api.dart';
import 'package:PiliPlus/pages/live_room/caption/live_caption_bridge.dart';
import 'package:PiliPlus/pages/live_room/caption/live_caption_state.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

class LiveCaptionController extends GetxController {
  final RxBool enabled = false.obs;
  final RxBool starting = false.obs;
  final RxInt revision = 0.obs;
  final LiveCaptionState state = LiveCaptionState();

  StreamSubscription<Map<dynamic, dynamic>>? _eventSub;
  StreamSubscription<({int id, String text})>? _translationSub;
  CaptionTranslationQueue? _queue;
  Timer? _expireTimer;
  final Map<int, int> _lastTranslateMs = {};
  static const int _draftTranslateIntervalMs = 700;

  CaptionDisplayMode get mode =>
      CaptionDisplayMode.values[Pref.liveCaptionMode.clamp(0, 2)];

  Future<void> toggle() => enabled.value ? stop() : start();

  Future<void> start() async {
    if (!LiveCaptionBridge.isSupported || enabled.value || starting.value) {
      return;
    }
    starting.value = true;
    try {
      state.clear();
      _lastTranslateMs.clear();
      if (Pref.liveCaptionTranslate) {
        final queue = _queue = CaptionTranslationQueue(
          createIndexTranslateTranslator(),
          target: Pref.liveCaptionTarget,
        );
        _translationSub = queue.results.listen((result) {
          state.setTranslation(result.id, result.text);
          revision.value++;
        });
      }
      _eventSub = LiveCaptionBridge.events.listen(_onEvent);
      await LiveCaptionBridge.start(locale: Pref.liveCaptionLocale);
      enabled.value = true;
      _expireTimer = Timer.periodic(
        const Duration(milliseconds: 500),
        (_) => _expire(),
      );
    } on PlatformException catch (e) {
      await _release();
      SmartDialog.showToast(
        e.code == 'denied' ? '未授权,无法开启字幕' : '当前设备不支持端侧识别: ${e.message ?? ''}',
      );
    } catch (e) {
      await _release();
      SmartDialog.showToast('开启字幕失败: $e');
    } finally {
      starting.value = false;
    }
  }

  Future<void> stop() async {
    await _release();
    state.clear();
    revision.value++;
  }

  Future<void> _release() async {
    enabled.value = false;
    _expireTimer?.cancel();
    _expireTimer = null;
    await _eventSub?.cancel();
    _eventSub = null;
    await _translationSub?.cancel();
    _translationSub = null;
    _queue?.close();
    _queue = null;
    try {
      await LiveCaptionBridge.stop();
    } catch (_) {}
  }

  void _onEvent(Map<dynamic, dynamic> map) {
    if (map['type'] != 'caption') return;
    final event = CaptionEvent.fromMap(map);
    final line = state.apply(event);
    if (line == null) return;
    final queue = _queue;
    if (queue != null) {
      final now = event.ts;
      final last = _lastTranslateMs[line.id] ?? 0;
      if (line.isFinal) {
        _lastTranslateMs.remove(line.id);
        queue.enqueue(line.id, line.text);
      } else if (now - last >= _draftTranslateIntervalMs) {
        _lastTranslateMs[line.id] = now;
        queue.enqueue(line.id, line.text);
      }
    }
    revision.value++;
  }

  void _expire() {
    if (state.lines.isEmpty) return;
    state.expire(DateTime.now().millisecondsSinceEpoch);
    if (state.lines.isEmpty) revision.value++;
  }

  @override
  void onClose() {
    _release();
    super.onClose();
  }
}
