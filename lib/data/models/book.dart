enum BookStatus { importing, ready, error }

class Book {
  const Book({
    required this.id,
    required this.title,
    required this.filePath,
    required this.status,
    required this.addedAt,
    this.pageCount = 0,
    this.importedPages = 0,
    this.segmentCount = 0,
    this.currentSegment = 0,
    this.currentPage = 0,
    this.finished = false,
    this.lastOpenedAt,
    this.listenedMs = 0,
    this.error,
  });

  final int id;
  final String title;
  final String filePath;
  final BookStatus status;
  final DateTime addedAt;

  /// Páginas totales del PDF y páginas ya procesadas por el importador.
  final int pageCount;
  final int importedPages;

  /// Total de fragmentos (párrafos) y fragmento actual (índice global, 0-based).
  final int segmentCount;
  final int currentSegment;

  /// Página (0-based) del fragmento actual.
  final int currentPage;
  final bool finished;
  final DateTime? lastOpenedAt;
  final int listenedMs;
  final String? error;

  bool get isReady => status == BookStatus.ready;
  bool get isStarted => currentSegment > 0 || finished;

  double get progress {
    if (finished) return 1;
    if (segmentCount == 0) return 0;
    return (currentSegment / segmentCount).clamp(0.0, 1.0);
  }

  double get importProgress =>
      pageCount == 0 ? 0 : (importedPages / pageCount).clamp(0.0, 1.0);

  factory Book.fromMap(Map<String, Object?> m) => Book(
        id: m['id'] as int,
        title: m['title'] as String,
        filePath: m['file_path'] as String,
        status: BookStatus.values.byName(m['status'] as String),
        addedAt: DateTime.fromMillisecondsSinceEpoch(m['added_at'] as int),
        pageCount: m['page_count'] as int? ?? 0,
        importedPages: m['imported_pages'] as int? ?? 0,
        segmentCount: m['segment_count'] as int? ?? 0,
        currentSegment: m['current_segment'] as int? ?? 0,
        currentPage: m['current_page'] as int? ?? 0,
        finished: (m['finished'] as int? ?? 0) == 1,
        lastOpenedAt: m['last_opened_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['last_opened_at'] as int),
        listenedMs: m['listened_ms'] as int? ?? 0,
        error: m['error'] as String?,
      );
}
