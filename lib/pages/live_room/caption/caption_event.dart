class CaptionEvent {
  const CaptionEvent({
    required this.id,
    required this.text,
    required this.isFinal,
    required this.ts,
  });

  factory CaptionEvent.fromMap(Map<dynamic, dynamic> map) => CaptionEvent(
    id: (map['id'] as num).toInt(),
    text: map['text'] as String? ?? '',
    isFinal: map['isFinal'] as bool? ?? false,
    ts: (map['ts'] as num).toInt(),
  );

  final int id;
  final String text;
  final bool isFinal;
  final int ts;
}
