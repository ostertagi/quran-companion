import 'package:flutter_test/flutter_test.dart';
import 'package:quran_companion/core/environment.dart';
import 'package:quran_companion/data/catalog.dart';
import 'package:quran_companion/data/quran_repository.dart';
import 'package:quran_companion/data/verse.dart';
import 'package:quran_companion/data/verse_formatter.dart';
import 'package:quran_companion/features/reader/page_layout.dart';

import '../helpers.dart';

void main() {
  late AppEnvironment environment;
  setUpAll(() async => environment = await loadTestEnvironment());

  for (final version in QcfVersion.values) {
    test('the pages of QCF ${version.name} contain every verse once', () {
      final quran = environment.quran;
      final verses = [
        for (var page = 1; page <= pageCount; page++)
          ...quran.versesOf(page, version),
      ];
      expect(verses.map((v) => v.id), [
        for (var id = 1; id <= verseCount; id++) id,
      ]);
    });

    test('every line of QCF ${version.name} belongs to the right verse', () {
      final frames = <int>[];
      for (var page = 1; page <= pageCount; page++) {
        final verses = environment.quran.versesOf(page, version);
        final lines = parsePageLines(
          environment.glyphs.pageLines(page, version),
          verses,
        );
        expect(lines, isNotEmpty);
        frames.addAll(lines.whereType<SurahFrameLine>().map((l) => l.surah));

        final segments = lines
            .whereType<GlyphLine>()
            .expand((line) => line.segments)
            .toList();
        expect(
          {for (final segment in segments) segment.verse},
          verses.toSet(),
          reason: 'page $page',
        );
      }
      expect(frames, [for (var s = 1; s <= surahCount; s++) s]);
    });
  }

  test('juzs start at the expected verses', () {
    expect(environment.quran.startOfJuz(1), const Verse(1, 1));
    expect(environment.quran.startOfJuz(2), const Verse(2, 142));
    expect(environment.quran.startOfJuz(30), const Verse(78, 1));
  });

  test('the number of a verse can be removed from its text', () {
    final digit = RegExp('[0-9\u0660-\u0669\uFB50-\uFDFF﴿﴾]');
    for (final type in VerseType.values) {
      for (var id = 1; id <= verseCount; id++) {
        final text = withoutVerseNumber(
          environment.quran.verseText(Verse.fromId(id), type),
        );
        expect(text, isNotEmpty);
        expect(text, isNot(contains(digit)), reason: '$type, $id');
      }
    }
  });

  group('search', () {
    List<Verse> search(
      String query, {
      int fromPage = 1,
      int toPage = pageCount,
      Set<int>? surahs,
      bool wholeWord = false,
    }) => environment.quran.search(
      query,
      version: QcfVersion.v1,
      fromPage: fromPage,
      toPage: toPage,
      surahs: surahs,
      wholeWord: wholeWord,
    );

    test('ignores diacritics', () {
      expect(search('الْعَالَمِينَ'), isNotEmpty);
      expect(search('الْعَالَمِينَ'), search('العالمين'));
    });

    test('is limited to the given pages or surahs', () {
      expect(search('العالمين', toPage: 1), [const Verse(1, 2)]);
      expect(search('العالمين', surahs: {1}), [const Verse(1, 2)]);
    });

    test('matches whole words only on demand', () {
      final partial = search('عالم');
      final whole = search('عالم', wholeWord: true);
      expect(whole, isNotEmpty);
      expect(whole.length, lessThan(partial.length));
      expect(partial, containsAll(whole));
    });

    test('does not interpret wildcards', () {
      expect(search('%'), isEmpty);
      expect(search('_'), isEmpty);
      expect(search('  '), isEmpty);
    });

    test('finds surahs by name or number', () {
      expect(environment.quran.searchSurahs('2'), [2]);
      expect(environment.quran.searchSurahs('baqara'), [2]);
      expect(environment.quran.searchSurahs(''), hasLength(surahCount));
    });
  });

  test('bundled tafsir and translations have a text for each verse', () {
    for (final kind in ContentKind.values) {
      final bundled = environment.catalog
          .sources(kind)
          .where((source) => source.isBundled);
      expect(bundled, isNotEmpty);
      for (final source in bundled) {
        expect(environment.content.isInstalled(source), isTrue);
        for (var surah = 1; surah <= surahCount; surah++) {
          final count = surahVerseCounts[surah - 1];
          final texts = environment.content.texts(
            source,
            Verse(surah, 1),
            Verse(surah, count),
          );
          expect(texts, hasLength(count), reason: '${source.id}, $surah');
        }
      }
    }
  });

  test('every surah has a card in Arabic and English', () {
    for (var surah = 1; surah <= surahCount; surah++) {
      for (final arabic in [true, false]) {
        expect(
          environment.content.surahCard(surah, arabic: arabic),
          isNotEmpty,
        );
      }
    }
  });
}
