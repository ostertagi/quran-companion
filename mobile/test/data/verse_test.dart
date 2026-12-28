import 'package:flutter_test/flutter_test.dart';
import 'package:quran_companion/data/verse.dart';

void main() {
  test('the verse counts add up to the whole Quran', () {
    expect(surahVerseCounts, hasLength(surahCount));
    expect(surahVerseCounts.reduce((a, b) => a + b), verseCount);
  });

  test('ids and verses convert to each other', () {
    for (var id = 1; id <= verseCount; id++) {
      final verse = Verse.fromId(id);
      expect(verse.isValid, isTrue);
      expect(verse.id, id);
    }
    expect(Verse.fromId(8), const Verse(2, 1));
    expect(() => Verse.fromId(0), throwsRangeError);
    expect(() => Verse.fromId(verseCount + 1), throwsRangeError);
  });

  test('a basmalah precedes every surah but Al-Fatihah and At-Tawbah', () {
    expect(const Verse(1, 7).next, const Verse(2, 0));
    expect(const Verse(2, 0).next, const Verse(2, 1));
    expect(const Verse(8, 75).next, const Verse(9, 1));
    expect(const Verse(2, 1).previous, const Verse(2, 0));
    expect(const Verse(2, 0).previous, const Verse(1, 7));
    expect(const Verse(9, 1).previous, const Verse(8, 75));
  });

  test('walking through the Quran is symmetrical and has two ends', () {
    expect(Verse.first.previous, isNull);
    expect(Verse.last.next, isNull);
    var count = 1;
    var verse = Verse.first;
    for (var next = verse.next; next != null; next = verse.next) {
      expect(next.previous, verse);
      verse = next;
      count++;
    }
    expect(verse, Verse.last);
    expect(count, verseCount + 112);
  });

  test('file names are padded', () {
    expect(const Verse(2, 5).fileName, '002005');
  });
}
