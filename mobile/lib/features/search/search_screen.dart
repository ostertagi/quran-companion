import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/verse.dart';
import '../../widgets/verse_card.dart';

/// Searches the text of the Quran.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  var _showsFilters = false;
  var _wholeWord = false;
  var _bySurah = false;
  var _pages = RangeValues(1, pageCount.toDouble());
  final _surahs = <int>{};
  List<Verse>? _results;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search() {
    final query = _controller.text;
    setState(() {
      _results = query.trim().isEmpty
          ? null
          : ref
                .read(quranProvider)
                .search(
                  query,
                  version: ref.read(settingsProvider).qcfVersion,
                  wholeWord: _wholeWord,
                  fromPage: _pages.start.round(),
                  toPage: _pages.end.round(),
                  surahs: _bySurah ? _surahs : null,
                );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final results = _results;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            border: InputBorder.none,
          ),
          onSubmitted: (_) => _search(),
        ),
        actions: [
          IconButton(
            tooltip: l10n.filter,
            isSelected: _showsFilters,
            icon: const Icon(Icons.tune),
            onPressed: () => setState(() => _showsFilters = !_showsFilters),
          ),
          IconButton(
            tooltip: l10n.search,
            icon: const Icon(Icons.search),
            onPressed: () {
              FocusScope.of(context).unfocus();
              _search();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_showsFilters) _buildFilters(),
            if (results != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  results.isEmpty
                      ? l10n.noResults
                      : '${results.length} ${l10n.searchResults}',
                  style: context.textTheme.labelLarge,
                ),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: results?.length ?? 0,
                itemBuilder: (context, index) => VerseCard(
                  verse: results![index],
                  onTap: () {
                    ref
                        .read(currentVerseProvider.notifier)
                        .goTo(results[index]);
                    Navigator.pop(context);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final l10n = context.l10n;
    final names = ref.watch(surahNamesProvider);
    return Material(
      color: context.colors.surfaceContainer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
            title: Text(l10n.wholeWord),
            value: _wholeWord,
            onChanged: (value) {
              _wholeWord = value;
              _search();
            },
          ),
          SwitchListTile(
            title: Text(l10n.selectedSurahsOnly),
            value: _bySurah,
            onChanged: (value) {
              _bySurah = value;
              _search();
            },
          ),
          if (_bySurah)
            ListTile(
              title: Text(l10n.surahs),
              subtitle: Text(
                _surahs.isEmpty
                    ? '–'
                    : _surahs.map((surah) => names[surah - 1]).join(', '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: _selectSurahs,
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(l10n.pages),
                      Text('${_pages.start.round()} – ${_pages.end.round()}'),
                    ],
                  ),
                  RangeSlider(
                    min: 1,
                    max: pageCount.toDouble(),
                    values: _pages,
                    onChanged: (values) => setState(() => _pages = values),
                    onChangeEnd: (_) => _search(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _selectSurahs() async {
    await showDialog<void>(
      context: context,
      builder: (_) => _SurahsDialog(_surahs),
    );
    if (mounted) _search();
  }
}

/// Adds and removes surahs from [selected].
class _SurahsDialog extends ConsumerStatefulWidget {
  const _SurahsDialog(this.selected);

  final Set<int> selected;

  @override
  ConsumerState<_SurahsDialog> createState() => _SurahsDialogState();
}

class _SurahsDialogState extends ConsumerState<_SurahsDialog> {
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.surahs),
    contentPadding: const EdgeInsets.symmetric(vertical: 12),
    content: SizedBox(
      width: double.maxFinite,
      child: ListView.builder(
        itemCount: surahCount,
        itemBuilder: (context, index) => CheckboxListTile(
          title: Text('${index + 1}. ${ref.watch(surahNamesProvider)[index]}'),
          value: widget.selected.contains(index + 1),
          onChanged: (checked) => setState(
            () => checked!
                ? widget.selected.add(index + 1)
                : widget.selected.remove(index + 1),
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => setState(widget.selected.clear),
        child: Text(context.l10n.clear),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: Text(MaterialLocalizations.of(context).okButtonLabel),
      ),
    ],
  );
}
