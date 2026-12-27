import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/catalog.dart';
import '../../data/user_data_repository.dart';
import '../../data/verse.dart';
import '../../data/verse_formatter.dart';
import '../../widgets/verse_card.dart';
import '../../widgets/verse_text.dart';
import '../downloads/downloads_screen.dart';

enum ContentTab { tafsir, translation, thoughts }

/// The tafsir and translation of a verse, and the thoughts of the user.
class ContentScreen extends ConsumerStatefulWidget {
  const ContentScreen({super.key, required this.verse, required this.tab});

  final Verse verse;
  final ContentTab tab;

  @override
  ConsumerState<ContentScreen> createState() => _ContentScreenState();
}

class _ContentScreenState extends ConsumerState<ContentScreen> {
  late Verse _verse = widget.verse.orFirst;

  void _move(int offset) =>
      setState(() => _verse = Verse.fromId(_verse.id + offset));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DefaultTabController(
      length: ContentTab.values.length,
      initialIndex: widget.tab.index,
      child: Scaffold(
        appBar: AppBar(
          title: Text(verseReference(ref, _verse)),
          actions: [
            IconButton(
              tooltip: l10n.previous,
              icon: const Icon(Icons.arrow_back_ios_new, size: 20),
              onPressed: _verse.id > 1 ? () => _move(-1) : null,
            ),
            IconButton(
              tooltip: l10n.next,
              icon: const Icon(Icons.arrow_forward_ios, size: 20),
              onPressed: _verse.id < verseCount ? () => _move(1) : null,
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.tafsir),
              Tab(text: l10n.translation),
              Tab(text: l10n.thoughts),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              _SourceView(ContentKind.tafsir, _verse),
              _SourceView(ContentKind.translation, _verse),
              _ThoughtsView(_verse, key: ValueKey(_verse)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceView extends ConsumerWidget {
  const _SourceView(this.kind, this.verse);

  final ContentKind kind;
  final Verse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = ref.watch(selectedSourceProvider(kind));
    final installed = ref.watch(installedSourcesProvider(kind));
    final nameOf = ref.watch(localizedNameProvider);
    final text = ref.watch(contentProvider).text(source, verse);

    return ListView(
      // Scrolls back to the top for each verse.
      key: ValueKey((verse, source)),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: DropdownButtonFormField<ContentSource>(
                key: ValueKey(source),
                initialValue: source,
                isExpanded: true,
                items: [
                  for (final item in installed)
                    DropdownMenuItem(
                      value: item,
                      child: Text(
                        nameOf(item.name),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (item) => ref
                    .read(settingsProvider.notifier)
                    .update(
                      (s) => kind == ContentKind.tafsir
                          ? s.copyWith(tafsirId: item!.id)
                          : s.copyWith(translationId: item!.id),
                    ),
              ),
            ),
            IconButton(
              tooltip: context.l10n.downloadManager,
              icon: const Icon(Icons.download_outlined),
              onPressed: () =>
                  context.push(const DownloadsScreen(tab: DownloadsTab.extras)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        VerseText(verse),
        const Divider(height: 32),
        SelectionArea(
          child: Directionality(
            textDirection: isRtl(text) ? TextDirection.rtl : TextDirection.ltr,
            child: HtmlWidget(
              contentToHtml(text, isPlainText: source.isPlainText),
              textStyle: TextStyle(
                fontSize: ref.watch(settingsProvider).contentFontSize,
                height: 1.7,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Edits the thoughts on a verse, which are saved when it is closed.
class _ThoughtsView extends ConsumerStatefulWidget {
  const _ThoughtsView(this.verse, {super.key});

  final Verse verse;

  @override
  ConsumerState<_ThoughtsView> createState() => _ThoughtsViewState();
}

class _ThoughtsViewState extends ConsumerState<_ThoughtsView>
    with AutomaticKeepAliveClientMixin {
  late final UserDataRepository _data = ref.read(userDataProvider);
  late final _controller = TextEditingController(
    text: _data.thoughts(widget.verse),
  );
  late final AppLifecycleListener _lifecycle;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // The system may kill the app at any time once it is in the background.
    _lifecycle = AppLifecycleListener(onInactive: _save);
  }

  void _save() => _data.saveThoughts(widget.verse, _controller.text);

  @override
  void dispose() {
    _save();
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _controller,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        decoration: InputDecoration(hintText: context.l10n.writeThoughts),
      ),
    );
  }
}
