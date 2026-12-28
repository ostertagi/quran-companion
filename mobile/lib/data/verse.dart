import 'package:flutter/foundation.dart';

/// Number of verses in each surah.
const surahVerseCounts = [
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, //
  111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73,
  54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60,
  49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52,
  44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19,
  26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3,
  6, 3, 5, 4, 5, 6,
];

const surahCount = 114;
const pageCount = 604;
const juzCount = 30;
const verseCount = 6236;

final List<int> _surahOffsets = () {
  var offset = 0;
  return [for (final count in surahVerseCounts) (offset += count) - count];
}();

/// A verse of the Quran.
///
/// [number] is 0 for the basmalah that is recited before the first verse of
/// every surah other than Al-Fatihah and At-Tawbah.
@immutable
class Verse implements Comparable<Verse> {
  const Verse(this.surah, this.number);

  /// The verse with the given [id], its 1-based position in the whole Quran.
  factory Verse.fromId(int id) {
    RangeError.checkValueInInterval(id, 1, verseCount, 'id');
    var surah = surahCount;
    while (_surahOffsets[surah - 1] >= id) {
      surah--;
    }
    return Verse(surah, id - _surahOffsets[surah - 1]);
  }

  static const first = Verse(1, 1);
  static const last = Verse(114, 6);

  final int surah;
  final int number;

  bool get isBasmalah => number == 0;

  /// Number of verses in the surah of this verse.
  int get surahLength => surahVerseCounts[surah - 1];

  /// This verse, or the first verse of the surah in case of a basmalah.
  Verse get orFirst => isBasmalah ? Verse(surah, 1) : this;

  int get id => _surahOffsets[surah - 1] + orFirst.number;

  bool get isValid =>
      surah >= 1 && surah <= surahCount && number >= 1 && number <= surahLength;

  static bool _hasBasmalah(int surah) => surah != 1 && surah != 9;

  /// The verse to start from when opening [surah].
  static Verse startOf(int surah) => Verse(surah, _hasBasmalah(surah) ? 0 : 1);

  /// The verse recited after this one, or null at the end of the Quran.
  Verse? get next {
    if (isBasmalah) return orFirst;
    if (id == verseCount) return null;
    final next = Verse.fromId(id + 1);
    return next.number == 1 ? startOf(next.surah) : next;
  }

  /// The verse recited before this one, or null at the start of the Quran.
  Verse? get previous {
    if (number == 1 && _hasBasmalah(surah)) return Verse(surah, 0);
    if (id == 1) return null;
    return Verse.fromId(id - 1);
  }

  /// File name used by recitations, e.g. `002005`.
  String get fileName =>
      '${'$surah'.padLeft(3, '0')}${'$number'.padLeft(3, '0')}';

  @override
  int compareTo(Verse other) => surah == other.surah
      ? number.compareTo(other.number)
      : surah.compareTo(other.surah);

  bool isWithin(Verse start, Verse end) =>
      compareTo(start) >= 0 && compareTo(end) <= 0;

  @override
  bool operator ==(Object other) =>
      other is Verse && other.surah == surah && other.number == number;

  @override
  int get hashCode => Object.hash(surah, number);

  @override
  String toString() => 'Verse($surah:$number)';
}
