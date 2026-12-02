import 'dart:async';

import '../db/app_database.dart';
import '../models/bookmark.dart';

class BookmarkRepository {
  BookmarkRepository(this._database);

  final AppDatabase _database;
  final _changes = StreamController<void>.broadcast();
  Stream<void> get changes => _changes.stream;

  Future<List<Bookmark>> forBook(int bookId) async {
    final db = await _database.db;
    final rows = await db.query(
      'bookmarks',
      where: 'book_id = ?',
      whereArgs: [bookId],
      orderBy: 'segment_idx',
    );
    return rows.map(Bookmark.fromMap).toList();
  }

  Future<void> add({
    required int bookId,
    required int segmentIndex,
    required int page,
    required String text,
    String? note,
  }) async {
    final db = await _database.db;
    final excerpt = text.length > 120 ? '${text.substring(0, 120)}…' : text;
    await db.insert('bookmarks', {
      'book_id': bookId,
      'segment_idx': segmentIndex,
      'page': page,
      'excerpt': excerpt,
      'note': note,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    _changes.add(null);
  }

  Future<void> delete(int id) async {
    final db = await _database.db;
    await db.delete('bookmarks', where: 'id = ?', whereArgs: [id]);
    _changes.add(null);
  }
}
