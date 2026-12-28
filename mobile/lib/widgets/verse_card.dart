import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/extensions.dart';
import '../core/providers.dart';
import '../data/verse.dart';
import 'verse_text.dart';

/// Location of a verse in the language of the app, e.g. "Al-Baqarah : 255".
String verseReference(WidgetRef ref, Verse verse) =>
    '${ref.watch(surahNamesProvider)[verse.surah - 1]} : '
    '${verse.orFirst.number}';

/// A verse in a list of search results or bookmarks.
class VerseCard extends ConsumerWidget {
  const VerseCard({
    super.key,
    required this.verse,
    required this.onTap,
    this.trailing,
  });

  final Verse verse;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    verseReference(ref, verse),
                    style: context.textTheme.labelLarge?.copyWith(
                      color: context.colors.primary,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            VerseText(verse, size: 20, textAlign: TextAlign.start),
          ],
        ),
      ),
    ),
  );
}
