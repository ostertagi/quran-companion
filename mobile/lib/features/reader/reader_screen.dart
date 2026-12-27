import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/playback_controller.dart';
import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/settings.dart';
import '../../data/verse.dart';
import '../../downloads/download_controller.dart';
import '../../downloads/download_job.dart';
import '../downloads/downloads_screen.dart';
import '../navigation/app_drawer.dart';
import '../navigation/navigation_sheet.dart';
import '../player/player_bar.dart';
import '../search/search_screen.dart';
import '../votd/verse_of_the_day.dart';
import 'mushaf_page.dart';
import 'verse_list_page.dart';

/// What each swipe displays, depending on the settings and the screen.
enum _ReaderLayout {
  mushaf,
  verseList,

  /// A mushaf page next to its verses.
  mushafAndVerses,

  /// Two mushaf pages, as in a printed copy.
  twoPages;

  static _ReaderLayout of(Settings settings, Size size) {
    if (size.width >= 720 && size.width > size.height) {
      return settings.readerMode == ReaderMode.doublePage
          ? twoPages
          : mushafAndVerses;
    }
    return settings.verseList ? verseList : mushaf;
  }

  int get pagesPerView => this == twoPages ? 2 : 1;

  int indexOf(int page) => (page - 1) ~/ pagesPerView;

  int firstPageOf(int index) => index * pagesPerView + 1;
}

/// The home of the app: the Quran and the player.
class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key});

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  PageController? _controller;
  var _layout = _ReaderLayout.mushaf;
  var _index = 0;

  /// Whether the reader is moving by itself, rather than being swiped.
  var _isMoving = false;
  var _isFullScreen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showVerseOfTheDayOnStart(context, ref);
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _updateLayout(_ReaderLayout layout) {
    if (_controller != null && layout == _layout) return;
    _layout = layout;
    _index = layout.indexOf(ref.read(currentPageProvider));
    final old = _controller;
    _controller = PageController(initialPage: _index);
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  Future<void> _showCurrentPage() async {
    final controller = _controller;
    final target = _layout.indexOf(ref.read(currentPageProvider));
    if (controller == null || !controller.hasClients) return;
    if (target == _index && !_isMoving) return;

    _isMoving = true;
    if ((target - _index).abs() == 1) {
      await controller.animateToPage(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      controller.jumpToPage(target);
    }
    _isMoving = false;
  }

  void _onPageChanged(int index) {
    setState(() => _index = index);
    if (_isMoving) return;
    // The recitation goes on when browsing other pages.
    if (ref.read(playbackProvider).isPlaying) return;
    if (_layout.indexOf(ref.read(currentPageProvider)) == index) return;
    ref
        .read(currentVerseProvider.notifier)
        .goToPage(_layout.firstPageOf(index));
  }

  void _setFullScreen(bool value) {
    setState(() => _isFullScreen = value);
    SystemChrome.setEnabledSystemUIMode(
      value ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  void _listen() {
    ref
      ..listen(jumpsProvider, (_, _) => _showCurrentPage())
      ..listen(currentPageProvider, (previous, _) {
        // Follows the recitation, unless the user has moved to another page.
        if (previous == null || _layout.indexOf(previous) == _index) {
          _showCurrentPage();
        }
      })
      ..listen(playbackProvider.select((s) => s.issue), (_, issue) {
        if (issue != null) _onPlaybackIssue(issue);
      })
      ..listen(finishedDownloadsProvider, (_, next) {
        if (next.value case final download?) {
          context.showMessage(
            download.status == DownloadStatus.completed
                ? context.l10n.downloadCompleted
                : context.l10n.downloadFailed,
          );
        }
      });
  }

  Future<void> _onPlaybackIssue(PlaybackIssue issue) async {
    ref.read(playbackProvider.notifier).clearIssue();
    if (issue == PlaybackIssue.failure) {
      context.showMessage(context.l10n.playbackFailed);
      return;
    }
    final confirmed = await confirmDownload(
      context,
      title: context.l10n.recitationNotFound,
      message: context.l10n.missingRecitation,
    );
    if (!confirmed || !mounted) return;
    ref.read(downloadsProvider.notifier).add([
      SurahJob(ref.read(reciterProvider), ref.read(currentVerseProvider).surah),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    _listen();
    final settings = ref.watch(settingsProvider);
    _updateLayout(_ReaderLayout.of(settings, MediaQuery.sizeOf(context)));

    final isAway =
        _index != _layout.indexOf(ref.watch(currentPageProvider)) &&
        ref.watch(playbackProvider.select((s) => s.isPlaying));

    return PopScope(
      canPop: !_isFullScreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setFullScreen(false);
      },
      child: Scaffold(
        appBar: _isFullScreen ? null : _buildAppBar(settings),
        drawer: _isFullScreen ? null : const AppDrawer(),
        // Both sides are used to turn pages.
        drawerEnableOpenDragGesture: false,
        body: SafeArea(
          bottom: _isFullScreen,
          child: Stack(
            children: [
              // The pages go from right to left in every language.
              Directionality(
                textDirection: TextDirection.rtl,
                child: PageView.builder(
                  key: ValueKey(_layout),
                  controller: _controller,
                  itemCount: pageCount ~/ _layout.pagesPerView,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) =>
                      _buildView(_layout.firstPageOf(index)),
                ),
              ),
              if (_isFullScreen)
                PositionedDirectional(
                  bottom: 4,
                  end: 4,
                  child: IconButton(
                    tooltip: context.l10n.exitFullScreen,
                    icon: const Icon(Icons.fullscreen_exit),
                    onPressed: () => _setFullScreen(false),
                  ),
                ),
            ],
          ),
        ),
        floatingActionButton: isAway
            ? FloatingActionButton.small(
                tooltip: context.l10n.backToCurrentVerse,
                onPressed: _showCurrentPage,
                child: const Icon(Icons.my_location),
              )
            : null,
        bottomNavigationBar: _isFullScreen ? null : const PlayerBar(),
      ),
    );
  }

  Widget _buildView(int page) => switch (_layout) {
    _ReaderLayout.mushaf => MushafPage(page),
    _ReaderLayout.verseList => _inAppDirection(VerseListPage(page)),
    _ReaderLayout.mushafAndVerses => Row(
      children: [
        Expanded(child: MushafPage(page)),
        const VerticalDivider(width: 1),
        Expanded(child: _inAppDirection(VerseListPage(page))),
      ],
    ),
    _ReaderLayout.twoPages => Row(
      children: [
        Expanded(child: MushafPage(page)),
        const VerticalDivider(width: 1),
        Expanded(child: MushafPage(page + 1)),
      ],
    ),
  };

  Widget _inAppDirection(Widget child) =>
      Directionality(textDirection: Directionality.of(context), child: child);

  PreferredSizeWidget _buildAppBar(Settings settings) {
    final l10n = context.l10n;
    final page = _layout.firstPageOf(_index);
    final quran = ref.watch(quranProvider);
    final current = ref.watch(currentVerseProvider);
    final verses = quran.versesOf(page, settings.qcfVersion);
    // A page can have several surahs: the one being read has priority.
    final verse = verses.contains(current.orFirst)
        ? current.orFirst
        : verses.first;
    final canToggle =
        _layout == _ReaderLayout.mushaf || _layout == _ReaderLayout.verseList;

    return AppBar(
      titleSpacing: 0,
      title: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showNavigationSheet(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ref.watch(surahNamesProvider)[verse.surah - 1],
                      style: context.textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${l10n.page} $page · ${l10n.juz} ${quran.juzOf(verse)}',
                      style: context.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      ),
      actions: [
        IconButton(
          tooltip: l10n.verseSearch,
          icon: const Icon(Icons.search),
          onPressed: () => context.push(const SearchScreen()),
        ),
        if (canToggle)
          IconButton(
            tooltip: settings.verseList ? l10n.mushafView : l10n.verseList,
            icon: Icon(
              settings.verseList
                  ? Icons.auto_stories_outlined
                  : Icons.view_agenda_outlined,
            ),
            onPressed: () => ref
                .read(settingsProvider.notifier)
                .update((s) => s.copyWith(verseList: !s.verseList)),
          ),
        IconButton(
          tooltip: l10n.fullScreen,
          icon: const Icon(Icons.fullscreen),
          onPressed: () => _setFullScreen(true),
        ),
      ],
    );
  }
}
