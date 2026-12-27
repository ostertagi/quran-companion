import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_companion/audio/playback_controller.dart';
import 'package:quran_companion/core/environment.dart';
import 'package:quran_companion/core/providers.dart';
import 'package:quran_companion/data/verse.dart';
import 'package:quran_companion/downloads/file_downloader.dart';

import '../fake_audio_engine.dart';
import '../helpers.dart';

void main() {
  late AppEnvironment environment;
  late FakeAudioEngine engine;
  late ProviderContainer container;

  setUp(() async {
    environment = await loadTestEnvironment();
    engine = FakeAudioEngine();
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(environment),
        audioEngineProvider.overrideWithValue(engine),
        fileDownloaderProvider.overrideWithValue(
          FileDownloader(MockClient((_) async => http.Response('', 404))),
        ),
      ],
    );
    container.listen(playbackProvider, (_, _) {});
  });

  PlaybackController controller() => container.read(playbackProvider.notifier);
  PlaybackState state() => container.read(playbackProvider);
  Verse current() => container.read(currentVerseProvider);
  void goTo(Verse verse) =>
      container.read(currentVerseProvider.notifier).goTo(verse);

  /// Ends the current clip, and lets the next one load.
  Future<void> completeClip() async {
    engine.completeClip();
    await pumpEventQueue();
  }

  void expectLoaded(List<Verse> verses) {
    final reciter = container.read(reciterProvider);
    expect(engine.loaded, verses.map(reciter.urlOf));
  }

  test('streams missing verses one after the other', () async {
    await controller().play();
    await completeClip();
    expectLoaded(const [Verse(1, 1), Verse(1, 2)]);
    expect(current(), const Verse(1, 2));
    expect(state().isPlaying, isTrue);
  });

  test('prefers downloaded files', () async {
    final file = environment.paths.recitation(
      container.read(reciterProvider),
      Verse.first,
    );
    await file.create(recursive: true);
    await controller().play();
    expect(engine.loaded.single, file.uri);
  });

  test('plays the bundled basmalah before a surah', () async {
    goTo(const Verse(1, 7));
    await controller().play();
    await completeClip();
    expect(current(), const Verse(2, 0));
    expect(engine.loaded.last.scheme, 'asset');
  });

  test('reports a missing verse when streaming is disabled', () async {
    container
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(streamMissing: false));
    await controller().play();
    expect(state().issue, PlaybackIssue.missingRecitation);
    expect(state().isActive, isFalse);
    expect(engine.loaded, isEmpty);
  });

  test('reports failures, and can then play again', () async {
    engine.loadError = 'offline';
    await controller().play();
    expect(state().issue, PlaybackIssue.failure);
    expect(engine.isPlaying, isFalse);

    engine.loadError = null;
    await controller().play();
    expect(state().issue, isNull);
    expect(state().isPlaying, isTrue);
  });

  test('follows the navigation while playing', () async {
    await controller().play();
    goTo(const Verse(36, 1));
    await pumpEventQueue();
    expectLoaded(const [Verse(1, 1), Verse(36, 1)]);
    expect(engine.isPlaying, isTrue);
  });

  test('loads the new verse after navigating while paused', () async {
    await controller().play();
    await controller().pause();
    goTo(const Verse(36, 1));
    await pumpEventQueue();
    expectLoaded(const [Verse(1, 1)]);
    await controller().play();
    expectLoaded(const [Verse(1, 1), Verse(36, 1)]);
  });

  test('resumes a paused verse without loading it again', () async {
    await controller().play();
    await controller().pause();
    await controller().play();
    expectLoaded(const [Verse(1, 1)]);
    expect(engine.isPlaying, isTrue);
  });

  test('stopping goes back to the start of the page', () async {
    goTo(const Verse(2, 10));
    await controller().play();
    await controller().stop();
    expect(current(), const Verse(2, 6));
    expect(state().isActive, isFalse);
  });

  test('repeats a range, then stops at its start', () async {
    const start = Verse(1, 2);
    await controller().repeat((
      start: start,
      end: const Verse(1, 3),
      repetitions: 2,
      verseFrequency: 1,
      pause: Duration.zero,
    ));
    for (var i = 0; i < 4; i++) {
      expect(state().repeat, isNotNull);
      await completeClip();
    }
    expectLoaded(const [Verse(1, 2), Verse(1, 3), Verse(1, 2), Verse(1, 3)]);
    expect(state().repeat, isNull);
    expect(engine.isPlaying, isFalse);
    expect(current(), start);
  });

  test(
    'a repetition paused between two verses resumes with the next',
    () async {
      await controller().repeat((
        start: const Verse(1, 2),
        end: const Verse(1, 3),
        repetitions: 1,
        verseFrequency: 1,
        pause: const Duration(milliseconds: 50),
      ));
      await completeClip();
      await controller().pause();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(current(), const Verse(1, 2));
      await controller().play();
      expect(current(), const Verse(1, 3));
      expectLoaded(const [Verse(1, 2), Verse(1, 3)]);
    },
  );

  test('leaving the range ends the repetition', () async {
    await controller().repeat((
      start: const Verse(1, 2),
      end: const Verse(1, 3),
      repetitions: 5,
      verseFrequency: 1,
      pause: Duration.zero,
    ));
    goTo(const Verse(2, 1));
    expect(state().repeat, isNull);
  });
}
