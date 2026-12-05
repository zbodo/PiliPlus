import 'package:PiliPlus/pages/live_room/caption/caption_event.dart';
import 'package:PiliPlus/pages/live_room/caption/live_caption_state.dart';
import 'package:flutter_test/flutter_test.dart';

CaptionEvent event(int id, String text, {bool isFinal = false, int ts = 0}) =>
    CaptionEvent(id: id, text: text, isFinal: isFinal, ts: ts);

void main() {
  displayModeTests();
  test('draft with same id overwrites text', () {
    final state = LiveCaptionState()
      ..apply(event(1, '你'))
      ..apply(event(1, '你好'));
    expect(state.lines.single.text, '你好');
  });

  test('final line ignores later drafts of same id', () {
    final state = LiveCaptionState()
      ..apply(event(1, '你好', isFinal: true))
      ..apply(event(1, '你好吗'));
    expect(state.lines.single.text, '你好');
    expect(state.lines.single.isFinal, isTrue);
  });

  test('keeps only the latest two lines', () {
    final state = LiveCaptionState()
      ..apply(event(1, 'a'))
      ..apply(event(2, 'b'))
      ..apply(event(3, 'c'));
    expect(state.lines.map((l) => l.id), [2, 3]);
  });

  test('blank or punctuation-only text is dropped', () {
    final state = LiveCaptionState()
      ..apply(event(1, '  '))
      ..apply(event(2, '。，!'));
    expect(state.lines, isEmpty);
  });

  test('expire clears lines after 3 seconds of silence', () {
    final state = LiveCaptionState()..apply(event(1, '你好', ts: 1000));
    state.expire(3999);
    expect(state.lines, hasLength(1));
    state.expire(4000);
    expect(state.lines, isEmpty);
  });

  test('translation attaches only to its own id', () {
    final state = LiveCaptionState()
      ..apply(event(1, 'a', isFinal: true))
      ..apply(event(2, 'b'))
      ..setTranslation(1, 'A')
      ..setTranslation(9, 'X');
    expect(state.lines[0].translation, 'A');
    expect(state.lines[1].translation, isNull);
  });
}

void displayModeTests() {
  group('captionTexts', () {
    final plain = CaptionLine(id: 1, text: '你好', isFinal: true, ts: 0);
    final translated = CaptionLine(id: 2, text: '你好', isFinal: true, ts: 0)
      ..translation = 'Hello';

    test('original ignores translation', () {
      expect(captionTexts(translated, CaptionDisplayMode.original), ['你好']);
    });
    test('translated falls back to original when translation missing', () {
      expect(captionTexts(plain, CaptionDisplayMode.translated), ['你好']);
      expect(captionTexts(translated, CaptionDisplayMode.translated), ['Hello']);
    });
    test('bilingual shows only original until translation arrives', () {
      expect(captionTexts(plain, CaptionDisplayMode.bilingual), ['你好']);
      expect(captionTexts(translated, CaptionDisplayMode.bilingual), [
        '你好',
        'Hello',
      ]);
    });
  });
}
