import 'dart:async';

import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';

class ListeningStats {
  const ListeningStats({
    required this.totalMs,
    required this.todayMs,
    required this.streakDays,
    required this.finishedBooks,
  });

  final int totalMs;
  final int todayMs;
  final int streakDays;
  final int finishedBooks;

  static const empty =
      ListeningStats(totalMs: 0, todayMs: 0, streakDays: 0, finishedBooks: 0);
}

/// Tiempo escuchado por día (para total, hoy y racha).
class StatsRepository {
  StatsRepository(this._database);

  final AppDatabase _database;
  final _changes = StreamController<void>.broadcast();
  Stream<void> get changes => _changes.stream;

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<void> addListening(int ms, {DateTime? at}) async {
    if (ms <= 0) return;
    final db = await _database.db;
    // Sin UPSERT: Android 7 trae SQLite 3.9 (UPSERT requiere 3.24).
    final key = dayKey(at ?? DateTime.now());
    await db.transaction((txn) async {
      await txn.rawInsert(
          'INSERT OR IGNORE INTO listening_days(day, ms) VALUES(?, 0)', [key]);
      await txn.rawUpdate(
          'UPDATE listening_days SET ms = ms + ? WHERE day = ?', [ms, key]);
    });
    _changes.add(null);
  }

  Future<ListeningStats> load() async {
    final db = await _database.db;
    final rows = await db.query('listening_days', orderBy: 'day DESC');
    final byDay = {for (final r in rows) r['day'] as String: r['ms'] as int};
    final total = byDay.values.fold<int>(0, (a, b) => a + b);
    final now = DateTime.now();
    final today = byDay[dayKey(now)] ?? 0;

    // Racha: días consecutivos con escucha, contando hoy o (si hoy aún no
    // se ha escuchado) desde ayer.
    var streak = 0;
    var day = DateTime(now.year, now.month, now.day);
    if (today == 0) day = day.subtract(const Duration(days: 1));
    while ((byDay[dayKey(day)] ?? 0) > 0) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }

    final finished = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM books WHERE finished = 1'),
        ) ??
        0;

    return ListeningStats(
      totalMs: total,
      todayMs: today,
      streakDays: streak,
      finishedBooks: finished,
    );
  }
}
