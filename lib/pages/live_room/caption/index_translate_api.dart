import 'package:PiliPlus/pages/live_room/caption/index_translate_translator.dart';
import 'package:dio/dio.dart';

IndexTranslateTranslator createIndexTranslateTranslator() {
  final dio = Dio(
    BaseOptions(
      baseUrl: IndexTranslateTranslator.baseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 8),
    ),
  );
  return IndexTranslateTranslator((text, target) async {
    final res = await dio.post<Map<String, dynamic>>(
      '/chat/completions',
      data: IndexTranslateTranslator.buildBody(text, target),
      options: Options(headers: {'Authorization': 'Bearer free'}),
    );
    final data = res.data;
    return data == null ? null : IndexTranslateTranslator.parseResponse(data);
  });
}
