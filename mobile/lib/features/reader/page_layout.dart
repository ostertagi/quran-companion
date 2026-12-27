import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../data/app_paths.dart';
import '../../data/quran_repository.dart';
import '../../data/verse.dart';

/// A line of a mushaf page.
sealed class PageLine {
  const PageLine();
}

/// The frame with the name of a surah that starts in the page.
class SurahFrameLine extends PageLine {
  const SurahFrameLine(this.surah);

  final int surah;
}

class BasmalahLine extends PageLine {
  const BasmalahLine();
}

class GlyphLine extends PageLine {
  const GlyphLine(this.segments);

  final List<GlyphSegment> segments;

  String get text => segments.map((segment) => segment.glyphs).join();
}

/// The part of a verse that is on a single line.
class GlyphSegment {
  const GlyphSegment(this.glyphs, this.verse, {required this.endsVerse});

  final String glyphs;
  final Verse verse;
  final bool endsVerse;
}

/// Parses the lines of a page, in which colons mark the end of [verses].
List<PageLine> parsePageLines(List<String> lines, List<Verse> verses) {
  final result = <PageLine>[];
  var index = 0;
  for (final line in lines) {
    if (line.startsWith('frame')) {
      result.add(SurahFrameLine(int.parse(line.split('_')[1])));
    } else if (line == 'bsml') {
      result.add(const BasmalahLine());
    } else {
      final parts = line.split(':');
      final segments = <GlyphSegment>[];
      for (final (position, glyphs) in parts.indexed) {
        final endsVerse = position < parts.length - 1;
        if (glyphs.isNotEmpty) {
          segments.add(
            GlyphSegment(
              glyphs,
              verses[min(index, verses.length - 1)],
              endsVerse: endsVerse,
            ),
          );
        }
        if (endsVerse) index++;
      }
      result.add(GlyphLine(segments));
    }
  }
  return result;
}

/// A mushaf page that is ready to be displayed.
@immutable
class PageLayout {
  const PageLayout({
    required this.page,
    required this.fontFamily,
    required this.lines,
    required this.verses,
    required this.widthFactor,
  });

  final int page;
  final String fontFamily;
  final List<PageLine> lines;
  final List<Verse> verses;

  /// Width of the longest line, for a font size of 1.
  final double widthFactor;
}

typedef PageKey = ({int page, QcfVersion version});

/// Loads the font of a mushaf page, and returns its family.
final pageFontProvider = FutureProvider.family<String, PageKey>((
  ref,
  key,
) async {
  final number = '${key.page}'.padLeft(3, '0');
  final family = 'QCF_${key.version.name}_$number';
  final loader = FontLoader(family)
    ..addFont(_fontData(key, ref.watch(pathsProvider)));
  await loader.load();
  return family;
});

Future<ByteData> _fontData(PageKey key, AppPaths paths) async =>
    switch (key.version) {
      QcfVersion.v1 => rootBundle.load(
        'assets/fonts/QCFV1/QCF_P${'${key.page}'.padLeft(3, '0')}.ttf',
      ),
      QcfVersion.v2 => ByteData.sublistView(
        await paths.qcfV2Font(key.page).readAsBytes(),
      ),
    };

final pageLayoutProvider = FutureProvider.family<PageLayout, PageKey>((
  ref,
  key,
) async {
  final family = await ref.watch(pageFontProvider(key).future);
  final verses = ref.watch(quranProvider).versesOf(key.page, key.version);
  final lines = parsePageLines(
    ref.watch(glyphsProvider).pageLines(key.page, key.version),
    verses,
  );

  const measuredSize = 100.0;
  var width = 0.0;
  for (final line in lines.whereType<GlyphLine>()) {
    final painter = TextPainter(
      text: TextSpan(
        text: line.text,
        style: TextStyle(fontFamily: family, fontSize: measuredSize),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    width = max(width, painter.width);
    painter.dispose();
  }

  return PageLayout(
    page: key.page,
    fontFamily: family,
    lines: lines,
    verses: verses,
    widthFactor: width / measuredSize,
  );
});
