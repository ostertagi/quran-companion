import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/providers.dart';
import '../core/theme.dart';
import '../data/quran_repository.dart';
import '../data/verse.dart';
import '../features/reader/page_layout.dart';

/// The text of a single verse, in the font selected by the user.
class VerseText extends ConsumerWidget {
  const VerseText(
    this.verse, {
    super.key,
    this.size,
    this.color,
    this.textAlign = TextAlign.center,
  });

  final Verse verse;

  /// Defaults to the size selected by the user.
  final double? size;
  final Color? color;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final quran = ref.watch(quranProvider);
    final version = settings.qcfVersion;

    final String? family;
    final String text;
    if (settings.verseType == VerseType.qcf) {
      final key = (page: quran.pageOf(verse, version), version: version);
      family = ref.watch(pageFontProvider(key)).value;
      text = breakableGlyphs(
        ref.watch(glyphsProvider).verseGlyphs(verse, version),
      );
    } else {
      family = settings.verseType.fontFamily;
      text = quran.verseText(verse, settings.verseType);
    }

    return Opacity(
      // The glyphs are meaningless until their font is loaded.
      opacity: family == null ? 0 : 1,
      child: Text(
        text,
        semanticsLabel: quran.plainText(verse),
        textAlign: textAlign,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: family,
          fontSize: size ?? settings.verseFontSize,
          color: color ?? ReaderColors.of(context).text,
          height: 1.9,
        ),
      ),
    );
  }
}

/// Lets lines break between [glyphs]: those of the second version of the QCF
/// fonts have no spaces between words.
String breakableGlyphs(String glyphs) =>
    glyphs.contains(' ') ? glyphs : glyphs.split('').join('\u200B');
