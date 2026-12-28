import 'package:sqlite3/sqlite3.dart';

import 'app_paths.dart';
import 'catalog.dart';
import 'verse.dart';

/// Read access to the tafsir and translation databases and to the surah cards.
class ContentRepository {
  ContentRepository(this._paths, this._surahCards);

  final AppPaths _paths;
  final Database _surahCards;
  final Map<ContentSource, Database> _open = {};

  bool isInstalled(ContentSource source) => _paths.content(source).existsSync();

  Database _database(ContentSource source) => _open[source] ??= sqlite3.open(
    _paths.content(source).path,
    mode: OpenMode.readOnly,
  );

  static final _footnote = RegExp('<sup foot_note=[^>]*>[^<]*</sup>');

  /// Content of [source] for [verse], or an empty string when it has none.
  String text(ContentSource source, Verse verse) =>
      texts(source, verse, verse)[verse] ?? '';

  /// Content of [source] from [start] to [end], two verses of the same surah.
  Map<Verse, String> texts(ContentSource source, Verse start, Verse end) {
    if (!isInstalled(source)) return const {};
    return {
      for (final row in _database(source).select(
        'SELECT aya, text FROM content '
        'WHERE sura = ? AND aya BETWEEN ? AND ?',
        [start.surah, start.number, end.number],
      ))
        Verse(start.surah, row.columnAt(0) as int):
            // The texts of these notes are not in the databases.
            ((row.columnAt(1) as String?) ?? '').replaceAll(_footnote, ''),
    };
  }

  /// HTML presentation of [surah].
  String surahCard(int surah, {required bool arabic}) =>
      _surahCards
              .select(
                'SELECT ${arabic ? 'text' : 'text_en'} FROM content '
                'WHERE sura = ?',
                [surah],
              )
              .single
              .columnAt(0)
          as String;

  void delete(ContentSource source) {
    if (source.isBundled) return;
    _open.remove(source)?.close();
    final file = _paths.content(source);
    if (file.existsSync()) file.deleteSync();
  }

  void close() {
    for (final database in _open.values) {
      database.close();
    }
    _open.clear();
  }
}
