import 'dart:async';

import 'package:PiliPlus/pages/live_room/caption/caption_translator.dart';
import 'package:PiliPlus/pages/live_room/caption/index_translate_translator.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeTranslator implements CaptionTranslator {
  FakeTranslator(this.handler);
  final Future<String?> Function(String text) handler;
  int active = 0;
  int maxActive = 0;
  final List<String> calls = [];

  @override
  Future<String?> translate(String text, {required String target}) async {
    calls.add(text);
    active++;
    if (active > maxActive) maxActive = active;
    try {
      return await handler(text);
    } finally {
      active--;
    }
  }
}

void main() {
  test('runs one request at a time and keeps ids', () async {
    final fake = FakeTranslator((text) async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return text.toUpperCase();
    });
    final queue = CaptionTranslationQueue(fake, target: 'en');
    final results = <({int id, String text})>[];
    queue.results.listen(results.add);
    queue
      ..enqueue(1, 'a')
      ..enqueue(2, 'b')
      ..enqueue(3, 'c');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(fake.maxActive, 1);
    expect(results.map((r) => (r.id, r.text)), [(1, 'A'), (2, 'B'), (3, 'C')]);
    queue.close();
  });

  test('timeout and errors are skipped and the queue continues', () async {
    final fake = FakeTranslator((text) async {
      if (text == 'slow') {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return 'late';
      }
      if (text == 'boom') throw Exception('x');
      return 'ok:$text';
    });
    final queue = CaptionTranslationQueue(
      fake,
      target: 'en',
      timeout: const Duration(milliseconds: 30),
    );
    final results = <({int id, String text})>[];
    queue.results.listen(results.add);
    queue
      ..enqueue(1, 'slow')
      ..enqueue(2, 'boom')
      ..enqueue(3, 'fine');
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(results.map((r) => (r.id, r.text)), [(3, 'ok:fine')]);
    queue.close();
  });

  test('pending item with same id is replaced by the latest text', () async {
    final gate = Completer<void>();
    final fake = FakeTranslator((text) async {
      if (text == 'a') await gate.future;
      return text;
    });
    final queue = CaptionTranslationQueue(fake, target: 'en')
      ..enqueue(1, 'a')
      ..enqueue(2, 'b')
      ..enqueue(2, 'b2');
    gate.complete();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(fake.calls, ['a', 'b2']);
    queue.close();
  });

  test('index translate body and response parsing', () {
    final body = IndexTranslateTranslator.buildBody('你好', 'en');
    expect(body['model'], 'Index-Translate-35B-A3B');
    expect((body['messages'] as List).last['content'], '你好');
    expect(
      IndexTranslateTranslator.parseResponse({
        'choices': [
          {
            'message': {'content': 'Hello'},
          },
        ],
      }),
      'Hello',
    );
    expect(IndexTranslateTranslator.parseResponse({}), isNull);
  });
}
