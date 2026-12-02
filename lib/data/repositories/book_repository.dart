import 'dart:async';

import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import '../models/book.dart';

class BookRepository {
  BookRepository(this._database);

  final AppDatabase _database;
  final _changes = StreamController<void>.broadcast();

  /// Emite cada vez que cambia cualquier libro (para refrescar la UI).
  Stream<void> get changes => _changes.stream;
  void _notify() => _changes.add(null);

  Future<List<Book>> all() async {
    final db = await _database.db;
    final rows = await db.query(
      'books',
      orderBy: 'COALESCE(last_opened_at, added_at) DESC',
    );
    return rows.map(Book.fromMap).toList();
  }

  Future<Book?> byId(int id) async {
    final db = await _database.db;
    final rows = await db.query('books', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Book.fromMap(rows.first);
  }

  Future<int> insertImporting({
    required String title,
    required String filePath,
  }) async {
    final db = await _database.db;
    final id = await db.insert('books', {
      'title': title,
      'file_path': filePath,
      'status': BookStatus.importing.name,
      'added_at': DateTime.now().millisecondsSinceEpoch,
    });
    _notify();
    return id;
  }

  Future<void> update(int id, Map<String, Object?> values,
      {bool notify = true}) async {
    final db = await _database.db;
    await db.update('books', values, where: 'id = ?', whereArgs: [id]);
    if (notify) _notify();
  }

  /// Guarda la posición exacta (fragmento + página).
  Future<void> saveProgress(
    int id, {
    required int segment,
    required int page,
    bool? finished,
  }) =>
      update(id, {
        'current_segment': segment,
        'current_page': page,
        if (finished != null) 'finished': finished ? 1 : 0,
        'last_opened_at': DateTime.now().millisecondsSinceEpoch,
      });

  Future<void> addListened(int id, int ms) async {
    final db = await _database.db;
    await db.rawUpdate(
      'UPDATE books SET listened_ms = listened_ms + ? WHERE id = ?',
      [ms, id],
    );
  }

  Future<void> resetProgress(int id) => update(id, {
        'current_segment': 0,
        'current_page': 0,
        'finished': 0,
      });

  Future<void> delete(int id) async {
    final db = await _database.db;
    await db.delete('books', where: 'id = ?', whereArgs: [id]);
    _notify();
  }

  Future<int> countFinished() async {
    final db = await _database.db;
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM books WHERE finished = 1'),
        ) ??
        0;
  }

  void dispose() => _changes.close();
}
