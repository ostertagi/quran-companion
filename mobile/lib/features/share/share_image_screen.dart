import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/catalog.dart';
import '../../data/quran_repository.dart';
import '../../data/settings.dart';
import '../../data/verse.dart';
import '../../data/verse_formatter.dart';
import '../../widgets/surah_frame.dart';
import '../../widgets/verse_fields.dart';

/// Creates an image of a range of verses, to share or save it.
class ShareImageScreen extends ConsumerStatefulWidget {
  const ShareImageScreen({super.key, required this.verse});

  final Verse verse;

  @override
  ConsumerState<ShareImageScreen> createState() => _ShareImageScreenState();
}

class _ShareImageScreenState extends ConsumerState<ShareImageScreen> {
  static const _pixelRatio = 1080 / _VerseImage.width;

  final _imageKey = GlobalKey();
  late int _start = widget.verse.orFirst.number;
  late int _end = _start;
  late AppThemeId _theme = ref.read(settingsProvider).theme;
  ContentSource? _source;
  double _verseSize = 22;
  double _contentSize = 14;

  int get _surah => widget.verse.surah;
  bool get _isValid => _start <= _end;

  Future<Uint8List> _render() async {
    final boundary =
        _imageKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return Uint8List.sublistView(data!);
    } finally {
      image.dispose();
    }
  }

  /// Runs [action] with the image, and reports its failure.
  Future<void> _withImage(
    Future<void> Function(Uint8List png, String name) action,
  ) async {
    try {
      await action(await _render(), 'quran-$_surah-$_start-$_end.png');
    } on Exception catch (error) {
      debugPrint('Could not create the image: $error');
      if (mounted) context.showMessage(context.l10n.imageError);
    }
  }

  Future<void> _share() => _withImage((png, name) async {
    final directory = ref.read(pathsProvider).cache;
    await directory.create(recursive: true);
    final file = File(p.join(directory.path, name));
    await file.writeAsBytes(png);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'image/png')]),
    );
  });

  Future<void> _save() => _withImage((png, name) async {
    final saved = await FilePicker.saveFile(
      fileName: name,
      bytes: png,
      mimeType: 'image/png',
    );
    if (saved != null && mounted) context.showMessage(context.l10n.imageSaved);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.shareAsImage),
        actions: [
          IconButton(
            tooltip: l10n.saveImage,
            icon: const Icon(Icons.save_alt),
            onPressed: _isValid ? _save : null,
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).shareButtonLabel,
            icon: const Icon(Icons.share),
            onPressed: _isValid ? _share : null,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ..._buildOptions(),
            const SizedBox(height: 16),
            if (_isValid)
              DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border.all(color: context.colors.outlineVariant),
                ),
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _imageKey,
                    child: _VerseImage(
                      surah: _surah,
                      start: _start,
                      end: _end,
                      theme: _theme,
                      source: _source,
                      verseSize: _verseSize,
                      contentSize: _contentSize,
                    ),
                  ),
                ),
              )
            else
              Text(
                l10n.invalidRange,
                style: TextStyle(color: context.colors.error),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildOptions() {
    final l10n = context.l10n;
    final nameOf = ref.watch(localizedNameProvider);
    return [
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: VerseNumberField(
              label: l10n.fromLabel,
              surah: _surah,
              value: _start,
              onChanged: (number) => setState(() => _start = number),
            ),
          ),
          Expanded(
            child: VerseNumberField(
              label: l10n.toLabel,
              surah: _surah,
              value: _end,
              onChanged: (number) => setState(() => _end = number),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<ContentSource?>(
        initialValue: _source,
        isExpanded: true,
        decoration: InputDecoration(labelText: l10n.beneathVerse),
        items: [
          DropdownMenuItem(child: Text(l10n.nothing)),
          for (final (kind, label) in [
            (ContentKind.tafsir, l10n.tafsir),
            (ContentKind.translation, l10n.translation),
          ])
            for (final source in ref.watch(installedSourcesProvider(kind)))
              DropdownMenuItem(
                value: source,
                child: Text(
                  '$label – ${nameOf(source.name)}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
        ],
        onChanged: (source) => setState(() => _source = source),
      ),
      const SizedBox(height: 16),
      SegmentedButton<AppThemeId>(
        segments: [
          ButtonSegment(value: AppThemeId.light, label: Text(l10n.themeLight)),
          ButtonSegment(value: AppThemeId.sepia, label: Text(l10n.themeSepia)),
          ButtonSegment(value: AppThemeId.dark, label: Text(l10n.themeDark)),
        ],
        selected: {_theme},
        onSelectionChanged: (themes) => setState(() => _theme = themes.single),
      ),
      const SizedBox(height: 8),
      _buildSize(
        l10n.verseFontSize,
        _verseSize,
        min: 14,
        max: 40,
        onChanged: (size) => setState(() => _verseSize = size),
      ),
      if (_source != null)
        _buildSize(
          l10n.contentFontSize,
          _contentSize,
          min: 8,
          max: 24,
          onChanged: (size) => setState(() => _contentSize = size),
        ),
    ];
  }

  Widget _buildSize(
    String label,
    double value, {
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) => Row(
    children: [
      Expanded(child: Text(label)),
      Expanded(
        flex: 2,
        child: Slider(
          value: value,
          min: min,
          max: max,
          divisions: (max - min).round(),
          onChanged: onChanged,
        ),
      ),
    ],
  );
}

/// The content of the image, in the colors of [theme].
class _VerseImage extends ConsumerWidget {
  const _VerseImage({
    required this.surah,
    required this.start,
    required this.end,
    required this.theme,
    required this.source,
    required this.verseSize,
    required this.contentSize,
  });

  static const width = 540.0;

  final int surah;
  final int start;
  final int end;
  final AppThemeId theme;
  final ContentSource? source;
  final double verseSize;
  final double contentSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ReaderColors.forTheme(theme);
    final settings = ref.watch(settingsProvider);
    final quran = ref.watch(quranProvider);
    // The glyphs of the QCF fonts depend on the page, so the verses are written
    // in the Hafs font instead.
    final type = settings.verseType == VerseType.qcf
        ? VerseType.hafs
        : settings.verseType;
    final verses = [
      for (var number = start; number <= end; number++) Verse(surah, number),
    ];
    final source = this.source;
    final contents = source == null
        ? const <Verse, String>{}
        : ref.watch(contentProvider).texts(source, verses.first, verses.last);

    final name = source == null
        ? ''
        : ' – ${ref.watch(localizedNameProvider)(source.name).split(' - ').last}';
    final range = start == end ? '$start' : '$start-$end';
    final verseStyle = TextStyle(
      fontFamily: type.fontFamily,
      fontSize: verseSize,
      height: 1.9,
      color: colors.text,
    );

    Widget verseText(String text) => Text(
      text,
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
      style: verseStyle,
    );

    return MediaQuery.withNoTextScaling(
      child: Container(
        width: width,
        color: colors.page,
        padding: const EdgeInsets.all(24),
        child: DefaultTextStyle(
          style: DefaultTextStyle.of(context).style
              .copyWith(color: colors.muted, fontSize: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SurahFrame(surah: surah, color: colors.text),
              const SizedBox(height: 12),
              if (source == null)
                verseText(verses.map((v) => quran.verseText(v, type)).join(' '))
              else
                for (final verse in verses) ...[
                  verseText(quran.verseText(verse, type)),
                  const SizedBox(height: 8),
                  if (contents[verse] case final text?)
                    Directionality(
                      textDirection: isRtl(text)
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      child: HtmlWidget(
                        contentToHtml(text, isPlainText: source.isPlainText),
                        buildAsync: false,
                        textStyle: TextStyle(
                          color: colors.text,
                          fontSize: contentSize,
                          height: 1.6,
                        ),
                      ),
                    ),
                  Divider(height: 24, color: colors.muted),
                ],
              const SizedBox(height: 12),
              Text(
                '${ref.watch(surahNamesProvider)[surah - 1]} $range$name',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  Image.asset('assets/images/logo.png', width: 18),
                  Text(context.l10n.appName),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
