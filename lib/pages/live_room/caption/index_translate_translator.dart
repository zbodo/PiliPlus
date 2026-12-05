import 'package:PiliPlus/pages/live_room/caption/caption_translator.dart';

typedef TranslateRequest =
    Future<String?> Function(String text, String target);

class IndexTranslateTranslator implements CaptionTranslator {
  IndexTranslateTranslator(this._request);

  static const String baseUrl = 'https://index-translate.bilibili.com/v1';
  static const String model = 'Index-Translate-35B-A3B';

  final TranslateRequest _request;

  @override
  Future<String?> translate(String text, {required String target}) =>
      _request(text, target);

  static Map<String, dynamic> buildBody(String text, String target) => {
    'model': model,
    'temperature': 0,
    'messages': [
      {
        'role': 'system',
        'content':
            'Translate live-stream subtitles into $target. Keep it short, '
            'output only the translation.',
      },
      {'role': 'user', 'content': text},
    ],
  };

  static String? parseResponse(Map<String, dynamic> json) {
    final choices = json['choices'];
    if (choices is List && choices.isNotEmpty) {
      final message = (choices.first as Map)['message'];
      if (message is Map) return message['content'] as String?;
    }
    return null;
  }
}
