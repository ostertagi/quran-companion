import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_companion/core/environment.dart';
import 'package:quran_companion/core/providers.dart';
import 'package:quran_companion/data/catalog.dart';
import 'package:quran_companion/downloads/download_controller.dart';
import 'package:quran_companion/downloads/download_job.dart';
import 'package:quran_companion/downloads/file_downloader.dart';

import '../helpers.dart';

void main() {
  late AppEnvironment environment;
  setUp(() async => environment = await loadTestEnvironment());

  ProviderContainer createContainer(MockClientStreamHandler handler) =>
      ProviderContainer.test(
        overrides: [
          environmentProvider.overrideWithValue(environment),
          fileDownloaderProvider.overrideWithValue(
            FileDownloader(MockClient.streaming(handler)),
          ),
        ],
      )..listen(downloadsProvider, (_, _) {});

  Future<http.StreamedResponse> respond(List<int> bytes, [int status = 200]) =>
      Future.value(
        http.StreamedResponse(
          Stream.value(bytes),
          status,
          contentLength: bytes.length,
        ),
      );

  List<File> leftovers() => [
    for (final entity in environment.paths.support.listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.part')) entity,
  ];

  test('downloads all the verses of a surah', () async {
    final requested = <String>{};
    final container = createContainer((request, _) {
      requested.add(request.url.pathSegments.last);
      return respond([1, 2, 3]);
    });
    final job = SurahJob(environment.catalog.reciters.first, 112);
    final controller = container.read(downloadsProvider.notifier);
    final finished = controller.finished.first;
    controller.add([job, job]);
    expect(container.read(downloadsProvider), hasLength(1));

    expect((await finished).status, DownloadStatus.completed);
    expect(requested, hasLength(4));
    expect(container.read(isInstalledProvider(job)), isTrue);
    expect(leftovers(), isEmpty);

    controller.add([job]);
    expect(
      container.read(downloadsProvider).where((d) => d.isPending),
      isEmpty,
    );
    controller.delete(job);
    expect(container.read(isInstalledProvider(job)), isFalse);
  });

  test('a stopped download leaves no partial file', () async {
    // The mock client cannot be aborted, so this needs an actual server.
    HttpOverrides.global = null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response
        ..contentLength = 10
        ..bufferOutput = false
        ..write('12345');
      await request.response.flush();
    });

    final token = CancelToken();
    final client = http.Client();
    addTearDown(client.close);
    final destination = File('${environment.paths.support.path}/file');
    await expectLater(
      FileDownloader(client).download(
        Uri.parse('http://127.0.0.1:${server.port}/file'),
        destination,
        cancelToken: token,
        onProgress: (_, _) => token.cancel(),
      ),
      throwsA(isA<DownloadCancelled>()),
    );
    expect(destination.existsSync(), isFalse);
    expect(leftovers(), isEmpty);
  });

  test('stopping empties the queue', () async {
    final container = createContainer((_, _) => respond([1]));
    final reciter = environment.catalog.reciters.first;
    final controller = container.read(downloadsProvider.notifier)
      ..add([SurahJob(reciter, 112), SurahJob(reciter, 113)])
      ..stopAll();
    await pumpEventQueue();
    expect(container.read(downloadsProvider), isEmpty);

    final finished = controller.finished.first;
    controller.add([SurahJob(reciter, 114)]);
    expect((await finished).status, DownloadStatus.completed);
  });

  test('rejects a tafsir that is not a database', () async {
    final container = createContainer(
      (_, _) => respond('<html>not found</html>'.codeUnits),
    );
    final source = environment.catalog
        .sources(ContentKind.tafsir)
        .firstWhere((source) => !source.isBundled);
    final controller = container.read(downloadsProvider.notifier);
    final finished = controller.finished.first;
    controller.add([ContentJob(source)]);
    expect((await finished).status, DownloadStatus.failed);
    expect(environment.content.isInstalled(source), isFalse);
  });

  group('FileDownloader', () {
    final url = Uri.parse('https://example.org/file');
    late File destination;
    setUp(() => destination = File('${environment.paths.support.path}/file'));

    test('fails on an HTTP error', () async {
      final downloader = FileDownloader(
        MockClient((_) async => http.Response('error', 404)),
      );
      await expectLater(
        downloader.download(url, destination),
        throwsA(isA<DownloadException>()),
      );
      expect(destination.existsSync(), isFalse);
      expect(leftovers(), isEmpty);
    });

    test('fails on a truncated file', () async {
      final downloader = FileDownloader(
        MockClient.streaming(
          (_, _) async => http.StreamedResponse(
            Stream.value([1, 2]),
            200,
            contentLength: 3,
          ),
        ),
      );
      await expectLater(
        downloader.download(url, destination),
        throwsA(isA<DownloadException>()),
      );
      expect(leftovers(), isEmpty);
    });
  });
}
