import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

final fileDownloaderProvider = Provider<FileDownloader>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return FileDownloader(client);
});

class DownloadException implements Exception {
  const DownloadException(this.message);

  final String message;

  @override
  String toString() => 'DownloadException: $message';
}

/// Thrown when a download is stopped through its [CancelToken].
class DownloadCancelled implements Exception {
  const DownloadCancelled();
}

class CancelToken {
  final _completer = Completer<void>();

  bool get isCancelled => _completer.isCompleted;
  Future<void> get whenCancelled => _completer.future;

  void cancel() {
    if (!isCancelled) _completer.complete();
  }
}

class FileDownloader {
  FileDownloader(this._client, {this.timeout = const Duration(seconds: 30)});

  final http.Client _client;

  /// How long to wait for the server, or for the next bytes of a file.
  final Duration timeout;
  var _partCount = 0;

  /// Downloads [url] to [destination], which only exists once it is complete.
  ///
  /// [onProgress] receives the number of bytes of each chunk, and the size of
  /// the file when the server sends it.
  Future<void> download(
    Uri url,
    File destination, {
    CancelToken? cancelToken,
    void Function(int chunk, int? total)? onProgress,
  }) async {
    await destination.parent.create(recursive: true);
    // The same file may be downloaded by the player and by a download job.
    final part = File('${destination.path}.${_partCount++}.part');
    final sink = part.openWrite();
    try {
      final response = await _client
          .send(
            http.AbortableRequest(
              'GET',
              url,
              abortTrigger: cancelToken?.whenCancelled,
            ),
          )
          .timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw DownloadException('HTTP ${response.statusCode} for $url');
      }

      var received = 0;
      await sink.addStream(
        response.stream.timeout(timeout).map((chunk) {
          received += chunk.length;
          onProgress?.call(chunk.length, response.contentLength);
          return chunk;
        }),
      );
      await sink.close();

      final expected = response.contentLength;
      if (received == 0 || (expected != null && received < expected)) {
        throw DownloadException('Incomplete response for $url');
      }
      if (cancelToken?.isCancelled ?? false) throw const DownloadCancelled();
      await part.rename(destination.path);
    } on Object {
      await sink.close().catchError((_) {});
      if (part.existsSync()) await part.delete();
      if (cancelToken?.isCancelled ?? false) throw const DownloadCancelled();
      rethrow;
    }
  }
}
