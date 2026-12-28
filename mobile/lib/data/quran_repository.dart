import 'package:sqlite3/sqlite3.dart';

import 'verse.dart';

/// Text used to display single verses.
enum VerseType {
  /// Glyphs of the font of the mushaf page.
  qcf('aya_text', null),
  hafs('aya_text', 'UthmanicHafs'),
  hafsAnnotated('aya_text_annotated', 'Emine'),
  warsh('aya_text_warsh', 'UthmanicWarsh');

  const VerseType(this.column, this.fontFamily);

  final String column;
  final String? fontFamily;
}

/// Version of the QCF page fonts. Verses are not on the same page in both.
enum QcfVersion { v1, v2 }

/// The quarter of a hizb that starts in a page.
typedef Rub = ({int number, int hizb});

/// Read access to the text and structure of the Quran.
///
/// The structure (pages, juz, ...) is loaded once in memory, as it is needed
/// for every page. Texts are read on demand.
class QuranRepository {
  QuranRepository(this._db) {
    // The databases have one row per verse, whose id is its position.
    final rows = _db.select(
      'SELECT a.jozz, a.hizb, a.rub, a.page, b.page '
      'FROM verses_v1 a JOIN verses_v2 b ON a.id = b.id ORDER BY a.id',
    );
    for (final (index, row) in rows.rows.indexed) {
      final verse = Verse.fromId(index + 1);
      _juz.add(row[0]! as int);
      final rub = row[2]! as int;
      for (final version in QcfVersion.values) {
        final page = row[3 + version.index]! as int;
        _pages[version.index].add(page);
        (_versesByPage[version.index][page] ??= []).add(verse);
        if (index == 0 || rub != rows.rows[index - 1][2]) {
          _rubs[version.index].putIfAbsent(
            page,
            () => (number: (rub - 1) % 4 + 1, hizb: row[1]! as int),
          );
        }
      }
    }
    for (final row in _db.select(
      'SELECT sura_name_ar, sura_name_en FROM verses_v1 '
      'WHERE aya_no = 1 ORDER BY id',
    )) {
      surahNamesAr.add(row.columnAt(0) as String);
      surahNamesEn.add(row.columnAt(1) as String);
    }
  }

  final Database _db;
  final List<int> _juz = [];
  final List<List<int>> _pages = [[], []];
  final List<Map<int, List<Verse>>> _versesByPage = [{}, {}];
  final List<Map<int, Rub>> _rubs = [{}, {}];

  final List<String> surahNamesAr = [];
  final List<String> surahNamesEn = [];

  int pageOf(Verse verse, QcfVersion version) =>
      _pages[version.index][verse.id - 1];

  int juzOf(Verse verse) => _juz[verse.id - 1];

  List<Verse> versesOf(int page, QcfVersion version) =>
      _versesByPage[version.index][page] ?? const [];

  Rub? rubStartingIn(int page, QcfVersion version) =>
      _rubs[version.index][page];

  Verse startOfJuz(int juz) => Verse.fromId(_juz.indexOf(juz) + 1);

  String surahName(int surah, {required bool arabic}) =>
      (arabic ? surahNamesAr : surahNamesEn)[surah - 1];

  /// The surahs whose name or number matches [query].
  List<int> searchSurahs(String query) {
    final text = query.trim().toLowerCase();
    return [
      for (var surah = 1; surah <= surahCount; surah++)
        if (text.isEmpty ||
            '$surah' == text ||
            surahNamesAr[surah - 1].contains(text) ||
            stripDiacritics(surahNamesAr[surah - 1]).contains(text) ||
            surahNamesEn[surah - 1].toLowerCase().contains(text))
          surah,
    ];
  }

  String verseText(Verse verse, VerseType type) =>
      _db
              .select('SELECT ${type.column} FROM verses_v1 WHERE id = ?', [
                verse.id,
              ])
              .single
              .columnAt(0)
          as String;

  /// Text of [verse] in the modern orthography, without diacritics.
  String plainText(Verse verse) =>
      _db
              .select('SELECT aya_text_emlaey FROM verses_v1 WHERE id = ?', [
                verse.id,
              ])
              .single
              .columnAt(0)
          as String;

  /// Searches [query] in the pages between [fromPage] and [toPage], or in
  /// [surahs] when given.
  List<Verse> search(
    String query, {
    required QcfVersion version,
    int fromPage = 1,
    int toPage = pageCount,
    Set<int>? surahs,
    bool wholeWord = false,
  }) {
    final text = stripDiacritics(query).trim();
    if (text.isEmpty) return const [];

    final escaped = text.replaceAllMapped(
      RegExp(r'[\\%_]'),
      (match) => '\\${match[0]}',
    );
    final rows = _db.select(
      "SELECT id FROM verses_v1 WHERE ' ' || aya_text_emlaey || ' ' "
      r"LIKE ? ESCAPE '\' ORDER BY id",
      [wholeWord ? '% $escaped %' : '%$escaped%'],
    );
    return [
      for (final row in rows)
        if (Verse.fromId(row.columnAt(0) as int) case final verse
            when surahs != null
                ? surahs.contains(verse.surah)
                : pageOf(verse, version) >= fromPage &&
                      pageOf(verse, version) <= toPage)
          verse,
    ];
  }

  static final _diacritics = RegExp('[\u064B-\u065F\u0670\u0640]');

  static String stripDiacritics(String text) =>
      text.replaceAll(_diacritics, '');
}
