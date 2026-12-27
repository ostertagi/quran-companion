import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/extensions.dart';
import '../../core/providers.dart';
import '../../data/catalog.dart';
import '../../data/quran_repository.dart';
import '../../data/verse.dart';
import '../../downloads/download_controller.dart';
import '../../downloads/download_job.dart';
import '../player/player_bar.dart';

enum DownloadsTab { recitations, extras, queue }

/// Asks whether to download files that are needed.
Future<bool> confirmDownload(
  BuildContext context, {
  required String title,
  required String message,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.download),
          ),
        ],
      ),
    ) ??
    false;

/// Downloads recitations, tafasir, translations and page fonts.
class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key, this.tab = DownloadsTab.recitations});

  final DownloadsTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pending = ref.watch(
      downloadsProvider.select((all) => all.where((d) => d.isPending).length),
    );
    return DefaultTabController(
      length: DownloadsTab.values.length,
      initialIndex: tab.index,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.downloadManager),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.recitations),
              Tab(text: l10n.extras),
              Tab(
                child: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  offset: const Offset(16, -4),
                  child: Text(l10n.queue),
                ),
              ),
            ],
          ),
        ),
        body: const SafeArea(
          child: TabBarView(
            children: [_RecitersTab(), _ExtrasTab(), _QueueTab()],
          ),
        ),
      ),
    );
  }
}

class _RecitersTab extends ConsumerWidget {
  const _RecitersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameOf = ref.watch(localizedNameProvider);
    return ListView(
      children: [
        for (final reciter in ref.watch(sortedRecitersProvider))
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(nameOf(reciter.name)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(_ReciterScreen(reciter)),
          ),
      ],
    );
  }
}

class _ReciterScreen extends ConsumerWidget {
  const _ReciterScreen(this.reciter);

  final Reciter reciter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(surahNamesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(ref.watch(localizedNameProvider)(reciter.name)),
        actions: [
          IconButton(
            tooltip: context.l10n.downloadAll,
            icon: const Icon(Icons.download_for_offline_outlined),
            onPressed: () => ref.read(downloadsProvider.notifier).add([
              for (var surah = 1; surah <= surahCount; surah++)
                SurahJob(reciter, surah),
            ]),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView.builder(
          itemCount: surahCount,
          itemBuilder: (_, index) => _JobTile(
            SurahJob(reciter, index + 1),
            title: '${index + 1}. ${names[index]}',
          ),
        ),
      ),
    );
  }
}

class _ExtrasTab extends ConsumerWidget {
  const _ExtrasTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final catalog = ref.watch(catalogProvider);
    final nameOf = ref.watch(localizedNameProvider);
    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: context.textTheme.titleSmall?.copyWith(
          color: context.colors.primary,
        ),
      ),
    );

    return ListView(
      children: [
        title(l10n.pageFont),
        _JobTile(const QcfV2Job(), title: l10n.qcfV2),
        for (final (label, sources) in [
          (l10n.tafsir, catalog.tafasir),
          (l10n.translation, catalog.translations),
        ]) ...[
          title(label),
          for (final source in sources)
            if (!source.isBundled)
              _JobTile(ContentJob(source), title: nameOf(source.name)),
        ],
      ],
    );
  }
}

/// Something that can be downloaded, and then deleted.
class _JobTile extends ConsumerWidget {
  const _JobTile(this.job, {required this.title});

  final DownloadJob job;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final download = ref.watch(
      downloadsProvider.select(
        (all) => all.where((d) => d.job == job).firstOrNull,
      ),
    );
    final controller = ref.read(downloadsProvider.notifier);

    final Widget trailing;
    if (download != null && download.isPending) {
      trailing = IconButton(
        tooltip: l10n.stop,
        icon: SizedBox.square(
          dimension: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            value: download.status == DownloadStatus.queued
                ? 0
                : download.progress,
            backgroundColor: context.colors.outlineVariant,
          ),
        ),
        onPressed: () => controller.remove(job),
      );
    } else if (ref.watch(isInstalledProvider(job))) {
      trailing = IconButton(
        tooltip: l10n.remove,
        icon: const Icon(Icons.delete_outline),
        onPressed: () => _confirmDelete(context, ref),
      );
    } else {
      final failed = download?.status == DownloadStatus.failed;
      trailing = IconButton(
        tooltip: failed ? l10n.retry : l10n.download,
        color: failed ? context.colors.error : null,
        icon: Icon(failed ? Icons.refresh : Icons.download_outlined),
        onPressed: () => controller.add([job]),
      );
    }
    return ListTile(title: Text(title), trailing: trailing);
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(context.l10n.deleteFilesQuestion),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.remove),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (job is QcfV2Job) {
      ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(qcfVersion: QcfVersion.v1));
    }
    ref.read(downloadsProvider.notifier).delete(job);
  }
}

class _QueueTab extends ConsumerWidget {
  const _QueueTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final downloads = ref.watch(downloadsProvider);
    final controller = ref.read(downloadsProvider.notifier);
    if (downloads.isEmpty) return Center(child: Text(l10n.queueEmpty));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              TextButton(
                onPressed: downloads.any((d) => !d.isPending)
                    ? controller.clearFinished
                    : null,
                child: Text(l10n.clear),
              ),
              TextButton(
                onPressed: downloads.any((d) => d.isPending)
                    ? controller.stopAll
                    : null,
                child: Text(l10n.stop),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: downloads.length,
            itemBuilder: (context, index) => _QueueTile(downloads[index]),
          ),
        ),
      ],
    );
  }
}

class _QueueTile extends ConsumerWidget {
  const _QueueTile(this.download);

  final Download download;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final controller = ref.read(downloadsProvider.notifier);
    final nameOf = ref.watch(localizedNameProvider);
    final title = switch (download.job) {
      SurahJob(:final reciter, :final surah) =>
        '${nameOf(reciter.name)} – ${ref.watch(surahNamesProvider)[surah - 1]}',
      ContentJob(:final source) => nameOf(source.name),
      QcfV2Job() => '${l10n.pageFont} – ${l10n.qcfV2}',
    };

    return ListTile(
      title: Text(title),
      subtitle: switch (download.status) {
        DownloadStatus.queued => Text(l10n.queue),
        DownloadStatus.running => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            LinearProgressIndicator(value: download.progress),
            Text(
              '${(download.progress * 100).floor()} % · '
              '${_formatSpeed(download.bytesPerSecond)}',
            ),
          ],
        ),
        DownloadStatus.completed => Text(l10n.downloadCompleted),
        DownloadStatus.failed => Text(
          l10n.downloadFailed,
          style: TextStyle(color: context.colors.error),
        ),
      },
      trailing: switch (download.status) {
        DownloadStatus.completed => Icon(
          Icons.check_circle,
          color: context.colors.primary,
        ),
        DownloadStatus.failed => IconButton(
          tooltip: l10n.retry,
          icon: const Icon(Icons.refresh),
          onPressed: () => controller.add([download.job]),
        ),
        _ => IconButton(
          tooltip: l10n.stop,
          icon: const Icon(Icons.close),
          onPressed: () => controller.remove(download.job),
        ),
      },
    );
  }

  static String _formatSpeed(double bytesPerSecond) => bytesPerSecond >= 1 << 20
      ? '${(bytesPerSecond / (1 << 20)).toStringAsFixed(1)} MB/s'
      : '${(bytesPerSecond / (1 << 10)).round()} KB/s';
}
