/// Fragmento de texto que se lee de una sola vez con el TTS.
class Segment {
  const Segment({
    required this.bookId,
    required this.index,
    required this.page,
    required this.text,
  });

  final int bookId;

  /// Posición global dentro del libro (0-based, consecutiva).
  final int index;

  /// Página del PDF (0-based).
  final int page;
  final String text;

  factory Segment.fromMap(Map<String, Object?> m) => Segment(
        bookId: m['book_id'] as int,
        index: m['idx'] as int,
        page: m['page'] as int,
        text: m['text'] as String,
      );
}
