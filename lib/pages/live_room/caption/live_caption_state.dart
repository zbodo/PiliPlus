import 'package:PiliPlus/pages/live_room/caption/caption_event.dart';

class CaptionLine {
  CaptionLine({
    required this.id,
    required this.text,
    required this.isFinal,
    required this.ts,
  });

  final int id;
  String text;
  bool isFinal;
  int ts;
  String? translation;
}

class LiveCaptionState {
  static const int maxLines = 2;
  static const int expireMs = 3000;

  final List<CaptionLine> _lines = [];

  List<CaptionLine> get lines => List.unmodifiable(_lines);

  static final RegExp _blank = RegExp(r'^[\s\p{P}\p{S}]*$', unicode: true);

  CaptionLine? apply(CaptionEvent event) {
    final text = event.text.trim();
    if (_blank.hasMatch(text)) return null;
    final index = _lines.indexWhere((line) => line.id == event.id);
    if (index >= 0) {
      final line = _lines[index];
      if (line.isFinal) return null;
      line
        ..text = text
        ..isFinal = event.isFinal
        ..ts = event.ts;
      return line;
    }
    final line = CaptionLine(
      id: event.id,
      text: text,
      isFinal: event.isFinal,
      ts: event.ts,
    );
    _lines.add(line);
    if (_lines.length > maxLines) {
      _lines.removeRange(0, _lines.length - maxLines);
    }
    return line;
  }

  void setTranslation(int id, String translation) {
    for (final line in _lines) {
      if (line.id == id) {
        line.translation = translation;
        return;
      }
    }
  }

  void expire(int nowMs) {
    if (_lines.isNotEmpty && nowMs - _lines.last.ts >= expireMs) {
      _lines.clear();
    }
  }

  void clear() => _lines.clear();
}

enum CaptionDisplayMode { original, translated, bilingual }

List<String> captionTexts(CaptionLine line, CaptionDisplayMode mode) {
  final translation = line.translation;
  return switch (mode) {
    CaptionDisplayMode.original => [line.text],
    CaptionDisplayMode.translated => [translation ?? line.text],
    CaptionDisplayMode.bilingual => [line.text, ?translation],
  };
}

final RegExp _cjk = RegExp(r'[\u3000-\u9fff\uac00-\ud7af\uff00-\uffef]');

String joinCaptionText(Iterable<String> parts) {
  final buffer = StringBuffer();
  for (final part in parts) {
    if (part.isEmpty) continue;
    if (buffer.isNotEmpty) {
      final text = buffer.toString();
      final cjkBoundary =
          _cjk.hasMatch(text[text.length - 1]) || _cjk.hasMatch(part[0]);
      if (!cjkBoundary) buffer.write(' ');
    }
    buffer.write(part);
  }
  return buffer.toString();
}

List<String> captionStreams(
  List<CaptionLine> lines,
  CaptionDisplayMode mode,
) {
  final original = joinCaptionText(lines.map((line) => line.text));
  final translated = joinCaptionText(
    lines.map((line) => line.translation ?? ''),
  );
  return switch (mode) {
    CaptionDisplayMode.original => [original],
    CaptionDisplayMode.translated => [
      translated.isEmpty ? original : translated,
    ],
    CaptionDisplayMode.bilingual => [original, if (translated.isNotEmpty) translated],
  };
}
