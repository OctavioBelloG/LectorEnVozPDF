import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/theme_controller.dart';
import '../data/db/app_database.dart';
import '../data/models/book.dart';
import '../data/models/bookmark.dart';
import '../data/models/segment.dart';
import '../data/repositories/book_repository.dart';
import '../data/repositories/bookmark_repository.dart';
import '../data/repositories/segment_repository.dart';
import '../data/repositories/stats_repository.dart';
import '../services/audio/tts_audio_handler.dart';
import '../services/pdf/pdf_import_service.dart';

final databaseProvider = Provider<AppDatabase>((ref) => AppDatabase());

final bookRepositoryProvider = Provider<BookRepository>((ref) {
  final repo = BookRepository(ref.watch(databaseProvider));
  ref.onDispose(repo.dispose);
  return repo;
});

final segmentRepositoryProvider =
    Provider((ref) => SegmentRepository(ref.watch(databaseProvider)));

final bookmarkRepositoryProvider =
    Provider((ref) => BookmarkRepository(ref.watch(databaseProvider)));

final statsRepositoryProvider =
    Provider((ref) => StatsRepository(ref.watch(databaseProvider)));

final importServiceProvider = Provider((ref) => PdfImportService(
      ref.watch(bookRepositoryProvider),
      ref.watch(segmentRepositoryProvider),
    ));

/// Se sobrescribe en `main()` con la instancia creada por AudioService.init
/// (debe ser única y vivir fuera del árbol de widgets).
final audioHandlerProvider = Provider<TtsAudioHandler>((ref) {
  return TtsAudioHandler(
    books: ref.watch(bookRepositoryProvider),
    segments: ref.watch(segmentRepositoryProvider),
    stats: ref.watch(statsRepositoryProvider),
    prefs: ref.watch(sharedPreferencesProvider),
  );
});

/// Vuelve a consultar cada vez que [changes] emite.
Stream<T> _watch<T>(Stream<void> changes, Future<T> Function() query) async* {
  yield await query();
  await for (final _ in changes) {
    yield await query();
  }
}

final booksProvider = StreamProvider<List<Book>>((ref) {
  final repo = ref.watch(bookRepositoryProvider);
  return _watch(repo.changes, repo.all);
});

final statsProvider = StreamProvider<ListeningStats>((ref) {
  final stats = ref.watch(statsRepositoryProvider);
  return _watch(stats.changes, stats.load);
});

final bookmarksProvider =
    StreamProvider.autoDispose.family<List<Bookmark>, int>((ref, bookId) {
  final repo = ref.watch(bookmarkRepositoryProvider);
  return _watch(repo.changes, () => repo.forBook(bookId));
});

/// Fragmentos de una página: el reproductor solo carga la página visible.
final pageSegmentsProvider =
    FutureProvider.autoDispose.family<List<Segment>, ({int bookId, int page})>(
  (ref, key) =>
      ref.watch(segmentRepositoryProvider).byPage(key.bookId, key.page),
);

final readerStateProvider = StreamProvider<ReaderState>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.state;
  yield* handler.stateStream;
});

final wordRangeProvider = StreamProvider<WordRange?>((ref) {
  return ref.watch(audioHandlerProvider).wordStream;
});
