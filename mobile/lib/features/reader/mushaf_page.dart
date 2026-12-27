import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/verse.dart';
import '../../widgets/surah_frame.dart';
import '../../widgets/verse_text.dart';
import '../betaqa/surah_card_sheet.dart';
import 'page_layout.dart';
import 'verse_actions.dart';

/// A page of the mushaf, with the current verse highlighted.
class MushafPage extends ConsumerWidget {
  const MushafPage(this.page, {super.key});

  static const _linesPerPage = 15;
  static const _maxWidth = 640.0;
  static const _infoHeight = 28.0;

  /// The longest line of a usual page, for a font size of 1. The first two
  /// pages have short lines that should not be much bigger than the others.
  static const _minWidthFactor = 11.5;

  // Distances between lines, for a font size of 1.
  static const _minPitch = 1.55;
  static const _maxPitch = 2.15;

  final int page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(settingsProvider.select((s) => s.qcfVersion));
    final layout = ref.watch(
      pageLayoutProvider((page: page, version: version)),
    );

    return ColoredBox(
      color: ReaderColors.of(context).page,
      child: switch (layout) {
        AsyncValue(:final value?) => _build(context, ref, value),
        AsyncValue(:final error?) => Center(child: Text('$error')),
        _ => const SizedBox.expand(),
      },
    );
  }

  Widget _build(BuildContext context, WidgetRef ref, PageLayout layout) {
    final (adaptive, fontSize) = ref.watch(
      settingsProvider.select((s) => (s.adaptiveFont, s.pageFontSize)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, constraints) => adaptive
            ? _buildFitted(layout, constraints)
            : _buildReflowed(layout, fontSize),
      ),
    );
  }

  /// Reproduces the lines of the printed page, in the largest size that fits.
  Widget _buildFitted(PageLayout layout, BoxConstraints constraints) {
    final width = min(constraints.maxWidth, _maxWidth);
    final height = constraints.maxHeight - 2 * _infoHeight;
    var fontSize = width / max(layout.widthFactor, _minWidthFactor);
    var pitch = height / _linesPerPage;

    // Wide pages are slightly reduced to fit the height, or else they scroll.
    final fit = pitch / (fontSize * _minPitch);
    final scrolls = fit < 0.7;
    if (scrolls) {
      pitch = fontSize * 1.7;
    } else if (fit < 1) {
      fontSize *= fit;
    }
    pitch = min(pitch, fontSize * _maxPitch);

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final line in layout.lines)
          SizedBox(
            width: width,
            height: pitch,
            child: _FittedLine(
              line,
              fontFamily: layout.fontFamily,
              fontSize: fontSize,
              pitch: pitch,
            ),
          ),
      ],
    );

    final header = _PageHeader(layout);
    final footer = _PageFooter(page);
    if (scrolls) {
      return SingleChildScrollView(
        child: Center(
          child: SizedBox(
            width: width,
            child: Column(children: [header, content, footer]),
          ),
        ),
      );
    }
    return Center(
      child: SizedBox(
        width: min(width, fontSize * layout.widthFactor + 24),
        child: Column(
          children: [
            header,
            Expanded(
              child: OverflowBox(
                maxWidth: width,
                child: Center(child: content),
              ),
            ),
            footer,
          ],
        ),
      ),
    );
  }

  /// Ignores the lines of the printed page, to display the text in any size.
  Widget _buildReflowed(PageLayout layout, double fontSize) {
    final blocks = <Widget>[];
    var segments = <GlyphSegment>[];
    void endParagraph() {
      if (segments.isEmpty) return;
      blocks.add(
        _GlyphText(
          segments: segments,
          fontFamily: layout.fontFamily,
          fontSize: fontSize,
          height: 1.8,
          wraps: true,
        ),
      );
      segments = [];
    }

    for (final line in layout.lines) {
      switch (line) {
        case GlyphLine():
          segments.addAll(line.segments);
        case SurahFrameLine() || BasmalahLine():
          endParagraph();
          blocks.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _OrnamentLine(line),
            ),
          );
      }
    }
    endParagraph();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PageHeader(layout),
          ...blocks,
          const SizedBox(height: 8),
          _PageFooter(page),
        ],
      ),
    );
  }
}

class _FittedLine extends StatelessWidget {
  const _FittedLine(
    this.line, {
    required this.fontFamily,
    required this.fontSize,
    required this.pitch,
  });

  final PageLine line;
  final String fontFamily;
  final double fontSize;
  final double pitch;

  @override
  Widget build(BuildContext context) => switch (line) {
    GlyphLine(:final segments) => _GlyphText(
      segments: segments,
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: pitch / fontSize,
      wraps: false,
    ),
    _ => _OrnamentLine(line),
  };
}

/// The frame of a surah, or a basmalah.
class _OrnamentLine extends StatelessWidget {
  const _OrnamentLine(this.line);

  final PageLine line;

  @override
  Widget build(BuildContext context) {
    final color = ReaderColors.of(context).text;
    if (line case SurahFrameLine(:final surah)) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showSurahCard(context, surah),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: SurahFrame(surah: surah, color: color),
        ),
      );
    }
    return Center(
      child: FractionallySizedBox(
        widthFactor: 0.72,
        child: BasmalahImage(color: color),
      ),
    );
  }
}

/// Glyphs in which each verse can be tapped.
class _GlyphText extends ConsumerStatefulWidget {
  const _GlyphText({
    required this.segments,
    required this.fontFamily,
    required this.fontSize,
    required this.height,
    required this.wraps,
  });

  final List<GlyphSegment> segments;
  final String fontFamily;
  final double fontSize;
  final double height;
  final bool wraps;

  @override
  ConsumerState<_GlyphText> createState() => _GlyphTextState();
}

class _GlyphTextState extends ConsumerState<_GlyphText> {
  final Map<Verse, TapGestureRecognizer> _recognizers = {};

  TapGestureRecognizer _recognizerOf(Verse verse) =>
      _recognizers[verse] ??= TapGestureRecognizer()
        ..onTap = () => showVerseActions(context, verse);

  @override
  void dispose() {
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReaderColors.of(context);
    final quran = ref.watch(quranProvider);
    final current = ref.watch(currentVerseProvider).orFirst;
    final colorsText = ref.watch(
      settingsProvider.select((s) => s.foregroundHighlight),
    );
    final currentStyle = colorsText
        ? TextStyle(color: colors.highlight)
        : TextStyle(backgroundColor: colors.highlightBackground);

    return RichText(
      softWrap: widget.wraps,
      overflow: TextOverflow.visible,
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
      text: TextSpan(
        style: TextStyle(
          fontFamily: widget.fontFamily,
          fontSize: widget.fontSize,
          height: widget.height,
          leadingDistribution: TextLeadingDistribution.even,
          color: colors.text,
        ),
        children: [
          for (final (index, segment) in widget.segments.indexed)
            TextSpan(
              text: widget.wraps
                  ? '${breakableGlyphs(segment.glyphs)}\u200B'
                  : segment.glyphs,
              // Screen readers cannot pronounce glyphs: they read the verse in
              // full at its last segment.
              semanticsLabel:
                  segment.endsVerse || index == widget.segments.length - 1
                  ? quran.plainText(segment.verse)
                  : ' ',
              style: segment.verse == current ? currentStyle : null,
              recognizer: _recognizerOf(segment.verse),
            ),
        ],
      ),
    );
  }
}

class _PageHeader extends ConsumerWidget {
  const _PageHeader(this.layout);

  final PageLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quran = ref.watch(quranProvider);
    final first = layout.verses.first;
    final juz = ref.watch(glyphsProvider).juzName(quran.juzOf(first));
    return _PageInfo(
      onTap: () => showSurahCard(context, first.surah),
      children: [
        Flexible(
          child: Text(
            'سورة ${quran.surahName(first.surah, arabic: true)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text('الجزء $juz'),
      ],
    );
  }
}

class _PageFooter extends ConsumerWidget {
  const _PageFooter(this.page);

  final int page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(settingsProvider.select((s) => s.qcfVersion));
    final rub = ref.watch(quranProvider).rubStartingIn(page, version);
    return _PageInfo(
      children: [
        Expanded(
          child: Text(rub == null ? '' : 'الربع ${rub.number.arabicDigits}'),
        ),
        Text(
          page.arabicDigits,
          style: TextStyle(color: ReaderColors.of(context).text),
        ),
        Expanded(
          child: Text(
            rub == null ? '' : 'الحزب ${rub.hizb.arabicDigits}',
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}

class _PageInfo extends StatelessWidget {
  const _PageInfo({required this.children, this.onTap});

  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: SizedBox(
      height: MushafPage._infoHeight,
      child: DefaultTextStyle(
        style: TextStyle(
          fontFamily: 'PakTypeNaskhBasic',
          fontSize: 14,
          color: ReaderColors.of(context).muted,
        ),
        child: MediaQuery.withNoTextScaling(
          child: Row(
            textDirection: TextDirection.rtl,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: children,
          ),
        ),
      ),
    ),
  );
}
