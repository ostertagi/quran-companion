import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import '../data/catalog.dart';
import 'download_job.dart';
import 'file_downloader.dart';

enum DownloadStatus { queued, running, completed, failed }

@immutable
class Download {
  const Download({
    required this.job,
    this.status = DownloadStatus.queued,
    this.progress = 0,
    this.bytesPerSecond = 0,
  });

  final DownloadJob job;
  final DownloadStatus status;

  /// From 0 to 1.
  final double progress;
  final double bytesPerSecond;

  bool get isPending =>
      status == DownloadStatus.queued || status == DownloadStatus.running;
}

final downloadsProvider = NotifierProvider<DownloadController, List<Download>>(
  DownloadController.new,
);

/// Emits the downloads that have just completed or failed.
final finishedDownloadsProvider = StreamProvider<Download>(
  (ref) => ref.watch(downloadsProvider.notifier).finished,
);

/// Whether the files of a job are on the device.
final isInstalledProvider = Provider.autoDispose.family<bool, DownloadJob>((
  ref,
  job,
) {
  ref.watch(filesRevisionProvider);
  return job.isInstalled(ref.watch(pathsProvider));
});

/// Runs downloads one after the other.
class DownloadController extends Notifier<List<Download>> {
  static const _parallelFiles = 4;
  static const _attempts = 3;

  final _finished = StreamController<Download>.broadcast();
  CancelToken? _cancelToken;

  Stream<Download> get finished => _finished.stream;

  @override
  List<Download> build() {
    ref.onDispose(() {
      _cancelToken?.cancel();
      _finished.close();
    });
    return const [];
  }

  /// Adds [jobs] to the queue, except for those already in it or installed.
  void add(Iterable<DownloadJob> jobs) {
    final paths = ref.read(pathsProvider);
    final pending = {
      for (final download in state)
        if (download.isPending) download.job,
    };
    final added = {
      for (final job in jobs)
        if (!pending.contains(job) && !job.isInstalled(paths)) job,
    };
    state = [
      for (final download in state)
        if (!added.contains(download.job)) download,
      for (final job in added) Download(job: job),
    ];
    if (_cancelToken == null) unawaited(_run());
  }

  /// Removes [job] from the queue, and stops it if it is running.
  void remove(DownloadJob job) {
    final isRunning = state.any(
      (d) => d.job == job && d.status == DownloadStatus.running,
    );
    state = [
      for (final download in state)
        if (download.job != job) download,
    ];
    if (isRunning) _cancelToken?.cancel();
  }

  void stopAll() {
    state = [
      for (final download in state)
        if (!download.isPending) download,
    ];
    _cancelToken?.cancel();
  }

  void clearFinished() => state = [
    for (final download in state)
      if (download.isPending) download,
  ];

  /// Deletes the files of [job].
  void delete(DownloadJob job) {
    if (job case ContentJob(:final source)) {
      // Its database may be open.
      ref.read(contentProvider).delete(source);
    } else {
      for (final file in job.files(ref.read(pathsProvider))) {
        if (file.destination.existsSync()) file.destination.deleteSync();
      }
    }
    state = [
      for (final download in state)
        if (download.job != job) download,
    ];
    ref.read(filesRevisionProvider.notifier).increment();
  }

  Future<void> _run() async {
    while (true) {
      final download = state
          .where((d) => d.status == DownloadStatus.queued)
          .firstOrNull;
      if (download == null) break;

      final token = _cancelToken = CancelToken();
      _update(Download(job: download.job, status: DownloadStatus.running));
      try {
        await _download(download.job, token);
        if (!ref.mounted) return;
        _finish(
          Download(
            job: download.job,
            status: DownloadStatus.completed,
            progress: 1,
          ),
        );
      } on DownloadCancelled {
        if (!ref.mounted) return;
      } on Object catch (error) {
        debugPrint('Download of ${download.job.id} failed: $error');
        if (!ref.mounted) return;
        _finish(Download(job: download.job, status: DownloadStatus.failed));
      }
      ref.read(filesRevisionProvider.notifier).increment();
    }
    _cancelToken = null;
  }

  Future<void> _download(DownloadJob job, CancelToken token) async {
    final all = job.files(ref.read(pathsProvider));
    final missing = [
      for (final file in all)
        if (!file.destination.existsSync()) file,
    ];
    var completed = all.length - missing.length;
    var bytes = 0;
    final watch = Stopwatch()..start();
    var lastUpdate = Duration.zero;

    void report({double currentFile = 0, bool force = false}) {
      if (token.isCancelled || !ref.mounted) return;
      if (!force &&
          watch.elapsed - lastUpdate < const Duration(milliseconds: 200)) {
        return;
      }
      lastUpdate = watch.elapsed;
      _update(
        Download(
          job: job,
          status: DownloadStatus.running,
          progress: (completed + currentFile) / all.length,
          bytesPerSecond: bytes * 1000 / (watch.elapsedMilliseconds + 1),
        ),
      );
    }

    final queue = missing.iterator;
    Future<void> worker() async {
      while (!token.isCancelled && queue.moveNext()) {
        var received = 0;
        await _downloadFile(
          queue.current,
          token,
          onStart: () => received = 0,
          onProgress: (chunk, total) {
            received += chunk;
            bytes += chunk;
            // The progress inside of a file only matters if it is alone.
            report(
              currentFile: all.length == 1 && total != null
                  ? received / total
                  : 0,
            );
          },
        );
        completed++;
        report(force: true);
      }
    }

    try {
      await Future.wait([
        for (var i = 0; i < _parallelFiles; i++) worker(),
      ], eagerError: true);
    } on Object {
      // Stops the other workers.
      token.cancel();
      rethrow;
    }
    if (token.isCancelled) throw const DownloadCancelled();

    if (job case ContentJob(:final source)) await _checkDatabase(source);
  }

  Future<void> _downloadFile(
    RemoteFile file,
    CancelToken token, {
    required void Function() onStart,
    required void Function(int chunk, int? total) onProgress,
  }) async {
    for (var attempt = 1; ; attempt++) {
      onStart();
      try {
        return await ref
            .read(fileDownloaderProvider)
            .download(
              file.url,
              file.destination,
              cancelToken: token,
              onProgress: onProgress,
            );
      } on DownloadCancelled {
        rethrow;
      } on Object {
        if (attempt == _attempts) rethrow;
        await Future.any([
          Future<void>.delayed(Duration(seconds: attempt)),
          token.whenCancelled,
        ]);
        if (token.isCancelled || !ref.mounted) throw const DownloadCancelled();
      }
    }
  }

  /// Makes sure that the server did not send, for example, an error page.
  Future<void> _checkDatabase(ContentSource source) async {
    final file = ref.read(pathsProvider).content(source);
    final header = await file.openRead(0, 15).expand((bytes) => bytes).toList();
    if (String.fromCharCodes(header) != 'SQLite format 3') {
      await file.delete();
      throw FileSystemException('Not a database', file.path);
    }
  }

  void _finish(Download download) {
    _update(download);
    _finished.add(download);
  }

  void _update(Download download) => state = [
    for (final other in state) other.job == download.job ? download : other,
  ];
}
