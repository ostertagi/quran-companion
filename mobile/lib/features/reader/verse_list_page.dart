import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/catalog.dart';
import '../../data/verse.dart';
import '../../data/verse_formatter.dart';
import '../../widgets/surah_frame.dart';
import '../../widgets/verse_text.dart';
import '../betaqa/surah_card_sheet.dart';
import 'verse_actions.dart';

/// The verses of a mushaf page one by one, with their translation.
class VerseListPage extends ConsumerStatefulWidget {
  const VerseListPage(this.page, {super.key});

  final int page;

  @override
  ConsumerState<VerseListPage> createState() => _VerseListPageState();
}

class _VerseListPageState extends ConsumerState<VerseListPage> {
  final _currentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _revealCurrentVerse(Duration.zero);
  }

  void _revealCurrentVerse(Duration duration) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _currentKey.currentContext;
      // The first verse is left below the frame of its surah.
      if (!mounted || context == null) return;
      Scrollable.ensureVisible(context, duration: duration, alignment: 0.2);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentVerseProvider, (_, _) {
      _revealCurrentVerse(const Duration(milliseconds: 300));
    });

    final colors = ReaderColors.of(context);
    final settings = ref.watch(settingsProvider);
    final verses = ref
        .watch(quranProvider)
        .versesOf(widget.page, settings.qcfVersion);
    final current = ref.watch(currentVerseProvider).orFirst;
    final translations = settings.showTranslation
        ? ref.watch(_pageTranslationsProvider(widget.page))
        : const <Verse, String>{};

    return ColoredBox(
      color: colors.page,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, verse) in verses.indexed) ...[
              if (verse.number == 1) ...[
                GestureDetector(
                  onTap: () => showSurahCard(context, verse.surah),
                  child: SurahFrame(surah: verse.surah, color: colors.text),
                ),
                if (Verse.startOf(verse.surah).isBasmalah)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 48,
                      vertical: 8,
                    ),
                    child: BasmalahImage(color: colors.text),
                  ),
              ],
              _VerseTile(
                key: verse == current ? _currentKey : null,
                verse: verse,
                isCurrent: verse == current,
                // Some translations group verses, and repeat the same text.
                translation:
                    index > 0 &&
                        (translations[verse] ?? '').isNotEmpty &&
                        translations[verse] == translations[verses[index - 1]]
                    ? '-'
                    : translations[verse],
                fontSize: settings.contentFontSize,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

final _pageTranslationsProvider = Provider.autoDispose
    .family<Map<Verse, String>, int>((ref, page) {
      final source = ref.watch(selectedSourceProvider(ContentKind.translation));
      final content = ref.watch(contentProvider);
      final verses = ref
          .watch(quranProvider)
          .versesOf(
            page,
            ref.watch(settingsProvider.select((s) => s.qcfVersion)),
          );
      final surahs = {for (final verse in verses) verse.surah};
      return {
        for (final surah in surahs)
          ...content.texts(
            source,
            verses.firstWhere((verse) => verse.surah == surah),
            verses.lastWhere((verse) => verse.surah == surah),
          ),
      };
    });

class _VerseTile extends StatelessWidget {
  const _VerseTile({
    super.key,
    required this.verse,
    required this.isCurrent,
    required this.translation,
    required this.fontSize,
  });

  final Verse verse;
  final bool isCurrent;
  final String? translation;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = ReaderColors.of(context);
    return Material(
      color: isCurrent ? colors.highlightBackground : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showVerseActions(context, verse),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VerseText(verse),
              if (translation case final text? when text.isNotEmpty)
                Text(
                  contentToPlainText(text),
                  textAlign: TextAlign.center,
                  textDirection: isRtl(text)
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  style: context.textTheme.bodyLarge?.copyWith(
                    fontSize: fontSize,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
