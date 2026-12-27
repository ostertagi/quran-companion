import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/playback_controller.dart';
import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/verse.dart';
import '../../data/verse_formatter.dart';
import '../../widgets/verse_card.dart';
import '../content/content_screen.dart';
import '../share/share_image_screen.dart';

/// Shows what can be done with [verse].
Future<void> showVerseActions(BuildContext context, Verse verse) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      // The actions use the context of the reader, as the sheet is closed.
      builder: (_) => _VerseActions(verse, readerContext: context),
    );

/// Copies the text of the verses from [start] to [end], in the same surah.
void copyVerses(BuildContext context, WidgetRef ref, Verse start, Verse end) {
  final quran = ref.read(quranProvider);
  final type = ref.read(settingsProvider).verseType;
  final surah = ref.read(surahNamesProvider)[start.surah - 1];
  String text(int number) =>
      withoutVerseNumber(quran.verseText(Verse(start.surah, number), type));

  Clipboard.setData(
    ClipboardData(
      text: start == end
          ? '{${text(start.number)}} [$surah:${start.number}]'
          : '{ ${[for (var i = start.number; i <= end.number; i++) '${text(i)} ($i)'].join(' ')} } [$surah]',
    ),
  );
  context.showMessage(context.l10n.verseCopied);
}

class _VerseActions extends ConsumerWidget {
  const _VerseActions(this.verse, {required this.readerContext});

  final Verse verse;
  final BuildContext readerContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final isBookmarked = ref.watch(bookmarksProvider).contains(verse);

    Widget action(IconData icon, String label, VoidCallback onTap) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      visualDensity: VisualDensity.compact,
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
    );

    return SingleChildScrollView(
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              verseReference(ref, verse),
              style: context.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            action(Icons.play_arrow, l10n.play, () {
              ref.read(currentVerseProvider.notifier).goTo(verse);
              ref.read(playbackProvider.notifier).play();
            }),
            action(
              Icons.touch_app_outlined,
              l10n.select,
              () => ref.read(currentVerseProvider.notifier).goTo(verse),
            ),
            action(
              Icons.menu_book_outlined,
              l10n.tafsir,
              () => readerContext.push(
                ContentScreen(verse: verse, tab: ContentTab.tafsir),
              ),
            ),
            action(
              Icons.translate,
              l10n.translation,
              () => readerContext.push(
                ContentScreen(verse: verse, tab: ContentTab.translation),
              ),
            ),
            action(
              Icons.edit_note,
              l10n.thoughts,
              () => readerContext.push(
                ContentScreen(verse: verse, tab: ContentTab.thoughts),
              ),
            ),
            const Divider(),
            action(
              Icons.copy,
              l10n.copyVerse,
              () => copyVerses(readerContext, ref, verse, verse),
            ),
            action(
              Icons.image_outlined,
              l10n.shareAsImage,
              () => readerContext.push(ShareImageScreen(verse: verse)),
            ),
            action(
              isBookmarked
                  ? Icons.bookmark_remove
                  : Icons.bookmark_add_outlined,
              isBookmarked ? l10n.removeBookmark : l10n.addBookmark,
              () {
                final added = ref
                    .read(bookmarksProvider.notifier)
                    .toggle(verse);
                readerContext.showMessage(
                  added ? l10n.bookmarkAdded : l10n.bookmarkRemoved,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
