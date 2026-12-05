import 'dart:async';
import 'dart:collection';

abstract class CaptionTranslator {
  Future<String?> translate(String text, {required String target});
}

class CaptionTranslationQueue {
  CaptionTranslationQueue(
    this._translator, {
    required this.target,
    this.timeout = const Duration(seconds: 8),
  });

  final CaptionTranslator _translator;
  final String target;
  final Duration timeout;

  final Queue<({int id, String text})> _pending = Queue();
  final StreamController<({int id, String text})> _results =
      StreamController.broadcast();
  bool _running = false;
  bool _closed = false;

  Stream<({int id, String text})> get results => _results.stream;

  void enqueue(int id, String text) {
    if (_closed) return;
    _pending.removeWhere((item) => item.id == id);
    _pending.add((id: id, text: text));
    if (!_running) _drain();
  }

  Future<void> _drain() async {
    _running = true;
    while (_pending.isNotEmpty && !_closed) {
      final item = _pending.removeFirst();
      try {
        final translated = await _translator
            .translate(item.text, target: target)
            .timeout(timeout);
        if (translated != null && translated.trim().isNotEmpty && !_closed) {
          _results.add((id: item.id, text: translated.trim()));
        }
      } catch (_) {}
    }
    _running = false;
  }

  void close() {
    _closed = true;
    _pending.clear();
    _results.close();
  }
}
