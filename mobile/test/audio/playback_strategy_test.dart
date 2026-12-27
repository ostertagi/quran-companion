import 'package:flutter_test/flutter_test.dart';
import 'package:quran_companion/audio/playback_strategy.dart';
import 'package:quran_companion/data/verse.dart';

void main() {
  List<Verse> recite(PlaybackStrategy strategy, Verse start) {
    final verses = <Verse>[];
    for (Verse? v = start; v != null; v = strategy.nextOf(v)) {
      verses.add(v);
    }
    return verses;
  }

  RepeatedPlayback repeat(
    Verse start,
    Verse end, {
    int repetitions = 1,
    int verseFrequency = 1,
  }) => RepeatedPlayback((
    start: start,
    end: end,
    repetitions: repetitions,
    verseFrequency: verseFrequency,
    pause: const Duration(seconds: 2),
  ));

  test('continuous playback stops at the end of the Quran', () {
    expect(recite(const ContinuousPlayback(), const Verse(114, 5)), const [
      Verse(114, 5),
      Verse(114, 6),
    ]);
  });

  test('verses are repeated in a row, then the range is', () {
    const a = Verse(1, 1);
    const b = Verse(1, 2);
    expect(recite(repeat(a, b, repetitions: 2, verseFrequency: 2), a), const [
      a, a, b, b, a, a, b, b, //
    ]);
  });

  test('a basmalah between surahs is neither repeated nor followed by a '
      'pause', () {
    final strategy = repeat(
      const Verse(1, 7),
      const Verse(2, 1),
      verseFrequency: 2,
    );
    expect(recite(strategy, const Verse(1, 7)), const [
      Verse(1, 7), Verse(1, 7), Verse(2, 0), Verse(2, 1), Verse(2, 1), //
    ]);
    expect(strategy.pauseAfter(const Verse(2, 0)), Duration.zero);
  });

  test('there is a pause after every verse but the very last', () {
    const verse = Verse(1, 1);
    final strategy = repeat(verse, verse, repetitions: 2);
    expect(strategy.pauseAfter(verse), const Duration(seconds: 2));
    strategy.nextOf(verse);
    expect(strategy.pauseAfter(verse), Duration.zero);
  });
}
