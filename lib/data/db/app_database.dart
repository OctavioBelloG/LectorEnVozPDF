import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Acceso único a la base SQLite. Se abre de forma perezosa en el primer uso.
class AppDatabase {
  AppDatabase({this.fileName = 'lector.db'});

  final String fileName;
  static const _version = 1;

  Future<Database>? _db;

  Future<Database> get db => _db ??= _open();

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    return openDatabase(
      p.join(dir, fileName),
      version: _version,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        final batch = db.batch()
          ..execute('''
            CREATE TABLE books(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              file_path TEXT NOT NULL,
              status TEXT NOT NULL,
              added_at INTEGER NOT NULL,
              page_count INTEGER NOT NULL DEFAULT 0,
              imported_pages INTEGER NOT NULL DEFAULT 0,
              segment_count INTEGER NOT NULL DEFAULT 0,
              current_segment INTEGER NOT NULL DEFAULT 0,
              current_page INTEGER NOT NULL DEFAULT 0,
              finished INTEGER NOT NULL DEFAULT 0,
              last_opened_at INTEGER,
              listened_ms INTEGER NOT NULL DEFAULT 0,
              error TEXT
            )''')
          ..execute('''
            CREATE TABLE segments(
              book_id INTEGER NOT NULL REFERENCES books(id) ON DELETE CASCADE,
              idx INTEGER NOT NULL,
              page INTEGER NOT NULL,
              text TEXT NOT NULL,
              PRIMARY KEY(book_id, idx)
            ) WITHOUT ROWID''')
          ..execute('CREATE INDEX segments_page ON segments(book_id, page)')
          ..execute('''
            CREATE TABLE bookmarks(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              book_id INTEGER NOT NULL REFERENCES books(id) ON DELETE CASCADE,
              segment_idx INTEGER NOT NULL,
              page INTEGER NOT NULL,
              excerpt TEXT NOT NULL,
              note TEXT,
              created_at INTEGER NOT NULL
            )''')
          ..execute('''
            CREATE TABLE listening_days(
              day TEXT PRIMARY KEY,
              ms INTEGER NOT NULL DEFAULT 0
            )''');
        await batch.commit(noResult: true);
      },
    );
  }
}
