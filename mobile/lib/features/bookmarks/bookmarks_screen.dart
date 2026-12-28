import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../widgets/verse_card.dart';

/// The bookmarked verses, which can be filtered by surah.
class BookmarksScreen extends ConsumerStatefulWidget {
  const BookmarksScreen({super.key});

  @override
  ConsumerState<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends ConsumerState<BookmarksScreen> {
  int? _surah;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bookmarks = ref.watch(bookmarksProvider);
    final names = ref.watch(surahNamesProvider);
    final surahs = {for (final verse in bookmarks) verse.surah};
    // The last bookmark of the selected surah may have been removed.
    final selected = surahs.contains(_surah) ? _surah : null;
    final shown = [
      for (final verse in bookmarks)
        if (selected == null || verse.surah == selected) verse,
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookmarks)),
      body: bookmarks.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(l10n.noBookmarks, textAlign: TextAlign.center),
              ),
            )
          : SafeArea(
              child: Column(
                children: [
                  if (surahs.length > 1)
                    SizedBox(
                      height: 56,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final surah in [null, ...surahs])
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: ChoiceChip(
                                label: Text(
                                  surah == null ? l10n.all : names[surah - 1],
                                ),
                                selected: surah == selected,
                                onSelected: (_) =>
                                    setState(() => _surah = surah),
                              ),
                            ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: shown.length,
                      itemBuilder: (context, index) => VerseCard(
                        verse: shown[index],
                        onTap: () {
                          ref
                              .read(currentVerseProvider.notifier)
                              .goTo(shown[index]);
                          Navigator.pop(context);
                        },
                        trailing: IconButton(
                          tooltip: l10n.removeBookmark,
                          icon: const Icon(Icons.bookmark_remove),
                          onPressed: () => ref
                              .read(bookmarksProvider.notifier)
                              .toggle(shown[index]),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
