import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/segment.dart';

/// Acceso paginado a los fragmentos: nunca se carga el libro entero en RAM.
class SegmentRepository {
  SegmentRepository(this._database);

  final AppDatabase _database;

  /// Inserta un lote de fragmentos (llamado por el importador).
  Future<void> insertBatch(
    int bookId,
    int firstIndex,
    List<({int page, String text})> items,
  ) async {
    final db = await _database.db;
    final batch = db.batch();
    for (var i = 0; i < items.length; i++) {
      batch.insert(
        'segments',
        {
          'book_id': bookId,
          'idx': firstIndex + i,
          'page': items[i].page,
          'text': items[i].text,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteForBook(int bookId) async {
    final db = await _database.db;
    await db.delete('segments', where: 'book_id = ?', whereArgs: [bookId]);
  }

  /// Ventana de [count] fragmentos a partir de [from].
  Future<List<Segment>> range(int bookId, int from, int count) async {
    final db = await _database.db;
    final rows = await db.query(
      'segments',
      where: 'book_id = ? AND idx >= ?',
      whereArgs: [bookId, from],
      orderBy: 'idx',
      limit: count,
    );
    return rows.map(Segment.fromMap).toList();
  }

  Future<List<Segment>> byPage(int bookId, int page) async {
    final db = await _database.db;
    final rows = await db.query(
      'segments',
      where: 'book_id = ? AND page = ?',
      whereArgs: [bookId, page],
      orderBy: 'idx',
    );
    return rows.map(Segment.fromMap).toList();
  }

  /// Primer fragmento en la página [page] o la siguiente con texto.
  Future<Segment?> firstAtOrAfterPage(int bookId, int page) async {
    final db = await _database.db;
    final rows = await db.query(
      'segments',
      where: 'book_id = ? AND page >= ?',
      whereArgs: [bookId, page],
      orderBy: 'idx',
      limit: 1,
    );
    return rows.isEmpty ? null : Segment.fromMap(rows.first);
  }

  /// Última página (<= [page]) que tiene texto, para navegar hacia atrás.
  Future<Segment?> firstAtOrBeforePage(int bookId, int page) async {
    final db = await _database.db;
    final rows = await db.rawQuery(
      'SELECT * FROM segments WHERE book_id = ? AND page = '
      '(SELECT MAX(page) FROM segments WHERE book_id = ? AND page <= ?) '
      'ORDER BY idx LIMIT 1',
      [bookId, bookId, page],
    );
    return rows.isEmpty ? null : Segment.fromMap(rows.first);
  }
}
