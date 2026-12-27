import 'package:sqlite3/sqlite3.dart';

import 'quran_repository.dart';
import 'verse.dart';

/// Read access to the glyphs of the QCF fonts.
class GlyphRepository {
  GlyphRepository(this._db);

  final Database _db;

  static String _column(QcfVersion version) => 'qcf_${version.name}';

  /// The lines of a mushaf page.
  ///
  /// A line is either `frame_<surah>`, `bsml` for the basmalah, or glyphs in
  /// which a colon marks the end of each verse.
  List<String> pageLines(int page, QcfVersion version) {
    final text =
        _db
                .select(
                  'SELECT ${_column(version)} FROM pages WHERE page_no = ?',
                  [page],
                )
                .single
                .columnAt(0)
            as String;
    return [
      for (final line in text.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
  }

  String verseGlyphs(Verse verse, QcfVersion version) =>
      _db
              .select(
                'SELECT ${_column(version)} FROM ayah_glyphs '
                'WHERE surah = ? AND ayah = ?',
                [verse.surah, verse.number],
              )
              .single
              .columnAt(0)
          as String;

  /// Name of [surah] in the QCF_BSML font.
  String surahName(int surah) =>
      _db
              .select('SELECT qcf_v1 FROM surah_glyphs WHERE surah = ?', [
                surah,
              ])
              .single
              .columnAt(0)
          as String;

  /// Ordinal of [juz] in Arabic letters.
  String juzName(int juz) =>
      _db
              .select('SELECT text FROM juz_glyphs WHERE juz = ? LIMIT 1', [
                juz,
              ])
              .single
              .columnAt(0)
          as String;
}
