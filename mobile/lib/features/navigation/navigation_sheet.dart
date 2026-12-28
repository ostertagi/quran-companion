import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/verse.dart';
import '../../widgets/verse_fields.dart';

/// Lets the user go to a surah, juz, page or verse.
Future<void> showNavigationSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: DefaultTabController(
          length: 3,
          child: Column(
            children: [
              TabBar(
                tabs: [
                  Tab(text: context.l10n.surah),
                  Tab(text: context.l10n.juz),
                  Tab(text: '${context.l10n.page} / ${context.l10n.verse}'),
                ],
              ),
              const Expanded(
                child: TabBarView(
                  children: [_SurahTab(), _JuzTab(), _PageTab()],
                ),
              ),
            ],
          ),
        ),
      ),
    );

class _SurahTab extends ConsumerStatefulWidget {
  const _SurahTab();

  @override
  ConsumerState<_SurahTab> createState() => _SurahTabState();
}

class _SurahTabState extends ConsumerState<_SurahTab> {
  static const _itemExtent = 60.0;

  late final ScrollController _controller = ScrollController(
    initialScrollOffset:
        (ref.read(currentVerseProvider).surah - 3).clamp(0, surahCount) *
        _itemExtent,
  );
  var _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quran = ref.watch(quranProvider);
    final version = ref.watch(settingsProvider).qcfVersion;
    final names = ref.watch(surahNamesProvider);
    final current = ref.watch(currentVerseProvider).surah;
    final surahs = quran.searchSurahs(_query);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.l10n.searchSurah,
            ),
            onChanged: (query) {
              setState(() => _query = query);
              if (_controller.hasClients) _controller.jumpTo(0);
            },
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _controller,
            itemExtent: _itemExtent,
            itemCount: surahs.length,
            itemBuilder: (context, index) {
              final surah = surahs[index];
              final page = quran.pageOf(Verse(surah, 1), version);
              return ListTile(
                selected: surah == current,
                leading: SizedBox(
                  width: 32,
                  child: Center(
                    child: Text('$surah', style: context.textTheme.titleMedium),
                  ),
                ),
                title: Text(names[surah - 1], maxLines: 1),
                subtitle: Text('${context.l10n.page} $page', maxLines: 1),
                onTap: () {
                  ref.read(currentVerseProvider.notifier).goToSurah(surah);
                  Navigator.pop(context);
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _JuzTab extends ConsumerWidget {
  const _JuzTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref
        .watch(quranProvider)
        .juzOf(ref.watch(currentVerseProvider));
    return GridView.extent(
      padding: const EdgeInsets.all(16),
      maxCrossAxisExtent: 80,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (var juz = 1; juz <= juzCount; juz++)
          ChoiceChip(
            showCheckmark: false,
            label: Center(child: Text('$juz')),
            selected: juz == current,
            onSelected: (_) {
              ref.read(currentVerseProvider.notifier).goToJuz(juz);
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}

class _PageTab extends ConsumerStatefulWidget {
  const _PageTab();

  @override
  ConsumerState<_PageTab> createState() => _PageTabState();
}

class _PageTabState extends ConsumerState<_PageTab> {
  late int _page = ref.read(currentPageProvider);
  late Verse _verse = ref.read(currentVerseProvider).orFirst;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final navigator = ref.read(currentVerseProvider.notifier);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          '${l10n.page} $_page',
          textAlign: TextAlign.center,
          style: context.textTheme.titleLarge,
        ),
        Row(
          children: [
            IconButton(
              tooltip: l10n.previous,
              icon: const Icon(Icons.remove),
              onPressed: _page > 1 ? () => setState(() => _page--) : null,
            ),
            Expanded(
              child: Slider(
                min: 1,
                max: pageCount.toDouble(),
                value: _page.toDouble(),
                onChanged: (value) => setState(() => _page = value.round()),
              ),
            ),
            IconButton(
              tooltip: l10n.next,
              icon: const Icon(Icons.add),
              onPressed: _page < pageCount
                  ? () => setState(() => _page++)
                  : null,
            ),
          ],
        ),
        FilledButton(
          onPressed: () {
            navigator.goToPage(_page);
            Navigator.pop(context);
          },
          child: Text('${l10n.page} $_page'),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Divider(),
        ),
        VerseField(
          value: _verse,
          onChanged: (verse) => setState(() => _verse = verse),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            navigator.goTo(_verse);
            Navigator.pop(context);
          },
          child: Text(l10n.goToVerse),
        ),
      ],
    );
  }
}
