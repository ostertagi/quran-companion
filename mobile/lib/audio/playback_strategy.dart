import '../data/verse.dart';

/// Decides which verse is recited after another.
abstract class PlaybackStrategy {
  const PlaybackStrategy();

  /// The verse to recite once [current] is finished, or null to stop.
  Verse? nextOf(Verse current);

  bool contains(Verse verse);

  /// Silence to leave between [current] and the next verse.
  Duration pauseAfter(Verse current) => Duration.zero;

  /// The verse to go back to when playback is stopped, or null for the first
  /// one of the page.
  Verse? get stopVerse => null;
}

/// Recites until the end of the Quran.
class ContinuousPlayback extends PlaybackStrategy {
  const ContinuousPlayback();

  @override
  Verse? nextOf(Verse current) => current.next;

  @override
  bool contains(Verse verse) => true;
}

/// Options of a [RepeatedPlayback].
typedef RepeatOptions = ({
  Verse start,
  Verse end,

  /// How many times the whole range is recited.
  int repetitions,

  /// How many times each verse is recited in a row.
  int verseFrequency,
  Duration pause,
});

/// Recites a range of verses several times.
class RepeatedPlayback extends PlaybackStrategy {
  RepeatedPlayback(this.options)
    : assert(options.start.compareTo(options.end) <= 0),
      assert(options.repetitions > 0 && options.verseFrequency > 0);

  final RepeatOptions options;
  int _repetition = 1;
  int _verseRepetition = 1;

  bool _isLastVerseRepetition(Verse verse) =>
      // The basmalah between two surahs is not a verse to memorize.
      verse.isBasmalah || _verseRepetition >= options.verseFrequency;

  @override
  Verse? nextOf(Verse current) {
    if (!_isLastVerseRepetition(current)) {
      _verseRepetition++;
      return current;
    }
    _verseRepetition = 1;
    if (current != options.end) return current.next;
    if (_repetition >= options.repetitions) return null;
    _repetition++;
    return options.start;
  }

  @override
  bool contains(Verse verse) => verse.isWithin(options.start, options.end);

  @override
  Duration pauseAfter(Verse current) {
    final isFinished =
        current == options.end &&
        _isLastVerseRepetition(current) &&
        _repetition >= options.repetitions;
    return isFinished || current.isBasmalah ? Duration.zero : options.pause;
  }

  @override
  Verse get stopVerse => options.start;
}
