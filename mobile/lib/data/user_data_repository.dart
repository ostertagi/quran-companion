import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import 'verse.dart';

/// A reading of the whole Quran, with the position it has reached.
@immutable
class Khatmah {
  const Khatmah({required this.id, required this.name, required this.verse});

  final int id;
  final String name;
  final Verse verse;
}

/// The bookmarks, khatmahs and thoughts of the user.
///
/// The tables have the same structure as in the desktop application. Their
/// `page` column depends on the page font, so it is written but never read.
class UserDataRepository {
  UserDataRepository(this._db, {required this.pageOf}) {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS khatmah(
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT,
        page INTEGER, surah INTEGER, number INTEGER);
      CREATE TABLE IF NOT EXISTS favorites(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        page INTEGER, surah INTEGER, number INTEGER);
      CREATE TABLE IF NOT EXISTS thoughts(
        id INTEGER PRIMARY KEY UNIQUE,
        page INTEGER, surah INTEGER, number INTEGER, text TEXT);
    ''');
  }

  final Database _db;
  final int Function(Verse verse) pageOf;

  // Bookmarks

  List<Verse> bookmarks() => [
    for (final row in _db.select(
      'SELECT DISTINCT surah, number FROM favorites ORDER BY surah, number',
    ))
      Verse(row.columnAt(0) as int, row.columnAt(1) as int),
  ];

  void addBookmark(Verse verse) => _db.execute(
    'INSERT INTO favorites(page, surah, number) '
    'SELECT ?1, ?2, ?3 WHERE NOT EXISTS '
    '(SELECT 1 FROM favorites WHERE surah = ?2 AND number = ?3)',
    [pageOf(verse), verse.surah, verse.number],
  );

  void removeBookmark(Verse verse) => _db.execute(
    'DELETE FROM favorites WHERE surah = ? AND number = ?',
    [verse.surah, verse.number],
  );

  // Khatmah

  List<Khatmah> khatmahs() => [
    for (final row in _db.select(
      'SELECT id, name, surah, number FROM khatmah ORDER BY id',
    ))
      Khatmah(
        id: row['id'] as int,
        name: row['name'] as String,
        verse: Verse(row['surah'] as int, row['number'] as int),
      ),
  ];

  int addKhatmah(String name, Verse verse, {int? id}) {
    _db.execute(
      'INSERT INTO khatmah(id, name, page, surah, number) '
      'VALUES (?, ?, ?, ?, ?)',
      [id, name, pageOf(verse), verse.surah, verse.number],
    );
    return _db.lastInsertRowId;
  }

  void moveKhatmah(int id, Verse verse) => _db.execute(
    'UPDATE khatmah SET page = ?, surah = ?, number = ? WHERE id = ?',
    [pageOf(verse), verse.surah, verse.number, id],
  );

  /// Renames a khatmah. Returns false when another one has the same name.
  bool renameKhatmah(int id, String name) {
    final taken = _db.select(
      'SELECT 1 FROM khatmah WHERE name = ? AND id != ?',
      [name, id],
    );
    if (taken.isNotEmpty) return false;
    _db.execute('UPDATE khatmah SET name = ? WHERE id = ?', [name, id]);
    return true;
  }

  void removeKhatmah(int id) =>
      _db.execute('DELETE FROM khatmah WHERE id = ?', [id]);

  // Thoughts

  String thoughts(Verse verse) {
    final rows = _db.select('SELECT text FROM thoughts WHERE id = ?', [
      verse.id,
    ]);
    return rows.isEmpty ? '' : rows.single.columnAt(0) as String;
  }

  Map<Verse, String> allThoughts() => {
    for (final row in _db.select(
      "SELECT surah, number, text FROM thoughts WHERE text != '' ORDER BY id",
    ))
      Verse(row.columnAt(0) as int, row.columnAt(1) as int):
          row.columnAt(2) as String,
  };

  void saveThoughts(Verse verse, String text) {
    if (text.trim().isEmpty) {
      _db.execute('DELETE FROM thoughts WHERE id = ?', [verse.id]);
    } else {
      _db.execute(
        'REPLACE INTO thoughts(id, page, surah, number, text) '
        'VALUES (?, ?, ?, ?, ?)',
        [verse.id, pageOf(verse), verse.surah, verse.number, text],
      );
    }
  }

  /// Runs [action] in a transaction, so that it applies fully or not at all.
  void transaction(void Function() action) {
    _db.execute('BEGIN');
    try {
      action();
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }
}
