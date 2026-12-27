import 'package:sqlite3/sqlite3.dart';

/// Stores the settings of the user as text.
class SettingsRepository {
  SettingsRepository(this._db) {
    _db.execute(
      'CREATE TABLE IF NOT EXISTS settings(key TEXT PRIMARY KEY, value TEXT)',
    );
  }

  final Database _db;

  Map<String, String> load() => {
    for (final row in _db.select('SELECT key, value FROM settings'))
      row.columnAt(0) as String: row.columnAt(1) as String,
  };

  void save(String key, String value) => _db.execute(
    'REPLACE INTO settings(key, value) VALUES (?, ?)',
    [key, value],
  );
}
