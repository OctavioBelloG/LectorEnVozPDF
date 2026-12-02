class Bookmark {
  const Bookmark({
    required this.id,
    required this.bookId,
    required this.segmentIndex,
    required this.page,
    required this.excerpt,
    required this.createdAt,
    this.note,
  });

  final int id;
  final int bookId;
  final int segmentIndex;
  final int page;

  /// Inicio del fragmento marcado, para reconocerlo en la lista.
  final String excerpt;
  final String? note;
  final DateTime createdAt;

  factory Bookmark.fromMap(Map<String, Object?> m) => Bookmark(
        id: m['id'] as int,
        bookId: m['book_id'] as int,
        segmentIndex: m['segment_idx'] as int,
        page: m['page'] as int,
        excerpt: m['excerpt'] as String,
        note: m['note'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}
