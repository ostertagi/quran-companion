import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import '../data/catalog.dart';
import '../data/verse.dart';
import '../downloads/file_downloader.dart';
import 'audio_engine.dart';
import 'playback_strategy.dart';

/// Overridden with the engine created when the app starts.
final audioEngineProvider = Provider<AudioEngine>(
  (ref) => throw UnimplementedError('audioEngineProvider is not overridden'),
);

final reciterProvider = Provider<Reciter>(
  (ref) => ref
      .watch(catalogProvider)
      .reciter(ref.watch(settingsProvider.select((s) => s.reciterId))),
);

final playbackProvider = NotifierProvider<PlaybackController, PlaybackState>(
  PlaybackController.new,
);

final playbackPositionProvider = StreamProvider<Duration>(
  (ref) => ref.watch(audioEngineProvider).positionStream,
);

final playbackDurationProvider = StreamProvider<Duration?>(
  (ref) => ref.watch(audioEngineProvider).durationStream,
);

enum PlaybackIssue {
  /// The verse is not downloaded, and streaming is disabled.
  missingRecitation,

  /// The verse could not be played or streamed.
  failure,
}

@immutable
class PlaybackState {
  const PlaybackState({
    this.isPlaying = false,
    this.isBuffering = false,
    this.isActive = false,
    this.repeat,
    this.issue,
  });

  final bool isPlaying;
  final bool isBuffering;

  /// Whether playback is started, and possibly paused.
  final bool isActive;

  /// Options of the current repetition, if any.
  final RepeatOptions? repeat;

  /// What prevented the last attempt to play.
  final PlaybackIssue? issue;

  PlaybackState copyWith({
    bool? isPlaying,
    bool? isBuffering,
    bool? isActive,
    RepeatOptions? Function()? repeat,
    PlaybackIssue? Function()? issue,
  }) => PlaybackState(
    isPlaying: isPlaying ?? this.isPlaying,
    isBuffering: isBuffering ?? this.isBuffering,
    isActive: isActive ?? this.isActive,
    repeat: repeat == null ? this.repeat : repeat(),
    issue: issue == null ? this.issue : issue(),
  );
}

/// Recites the current verse, then moves to the next ones.
class PlaybackController extends Notifier<PlaybackState>
    implements RemoteControls {
  late AudioEngine _engine;
  PlaybackStrategy _strategy = const ContinuousPlayback();
  Timer? _nextVerseTimer;

  /// The verse loaded in the engine.
  Verse? _loaded;

  /// Identifies the last call to [_load], as a newer one replaces it.
  int _loadId = 0;

  /// Whether this controller is changing the current verse itself.
  bool _isMoving = false;

  @override
  PlaybackState build() {
    _engine = ref.watch(audioEngineProvider)..remoteControls = this;
    _engine.setSpeed(ref.read(settingsProvider).playbackSpeed);

    final subscriptions = [
      _engine.playingStream.listen(
        (playing) => state = state.copyWith(isPlaying: playing),
      ),
      _engine.bufferingStream.listen(
        (buffering) => state = state.copyWith(isBuffering: buffering),
      ),
      _engine.completedStream.listen((_) => _onVerseCompleted()),
      _engine.errorStream.listen((_) => _fail(PlaybackIssue.failure)),
    ];
    ref
      ..onDispose(() {
        _loadId++;
        _nextVerseTimer?.cancel();
        for (final subscription in subscriptions) {
          subscription.cancel();
        }
      })
      ..listen(currentVerseProvider, (_, verse) {
        if (!_isMoving) _onNavigation(verse);
      })
      ..listen(reciterProvider, (_, _) => _onReciterChanged())
      ..listen(
        settingsProvider.select((s) => s.playbackSpeed),
        (_, speed) => _engine.setSpeed(speed),
      );
    return const PlaybackState();
  }

  /// Plays or resumes the current verse.
  @override
  Future<void> play() async {
    final verse = ref.read(currentVerseProvider);
    if (_loaded == verse) {
      state = state.copyWith(isActive: true, issue: () => null);
      // The verse is over when paused during the silence that follows it.
      if (_nextVerseTimer != null) return _advance(resume: true);
      await _engine.play();
    } else {
      await _load(verse, play: true);
    }
  }

  @override
  Future<void> pause() async {
    // The timer is kept as a marker that the verse is over.
    _nextVerseTimer?.cancel();
    await _engine.pause();
  }

  Future<void> togglePlaying() => state.isPlaying ? pause() : play();

  /// Stops playback and goes back to the start of the page or of the
  /// repetition.
  @override
  Future<void> stop() async {
    final verse =
        _strategy.stopVerse ??
        ref
            .read(currentVerseProvider.notifier)
            .firstOf(ref.read(currentPageProvider));
    await _reset();
    _moveTo(verse);
  }

  @override
  Future<void> next() async => ref.read(currentVerseProvider.notifier).next();

  @override
  Future<void> previous() async =>
      ref.read(currentVerseProvider.notifier).previous();

  Future<void> seek(Duration position) => _engine.seek(position);

  /// Starts to repeat a range of verses.
  Future<void> repeat(RepeatOptions options) async {
    _strategy = RepeatedPlayback(options);
    state = state.copyWith(repeat: () => options);
    _moveTo(options.start);
    await _load(options.start, play: true);
  }

  void clearIssue() => state = state.copyWith(issue: () => null);

  void _moveTo(Verse verse, {bool isAutomatic = false}) {
    _isMoving = true;
    try {
      ref
          .read(currentVerseProvider.notifier)
          .goTo(verse, isAutomatic: isAutomatic);
    } finally {
      _isMoving = false;
    }
  }

  void _onNavigation(Verse verse) {
    _cancelTimer();
    if (!_strategy.contains(verse)) _resetStrategy();
    if (_engine.isPlaying) {
      _load(verse, play: true);
    } else {
      _unload();
    }
  }

  void _onReciterChanged() {
    _cancelTimer();
    if (_engine.isPlaying) {
      _load(ref.read(currentVerseProvider), play: true);
    } else {
      _unload();
    }
  }

  void _onVerseCompleted() {
    if (_loaded == null || !_engine.isPlaying) return;
    final pause = _strategy.pauseAfter(_loaded!);
    _cancelTimer();
    if (pause == Duration.zero) {
      _advance();
    } else {
      _nextVerseTimer = Timer(pause, _advance);
    }
  }

  Future<void> _advance({bool resume = false}) async {
    _cancelTimer();
    final next = _strategy.nextOf(ref.read(currentVerseProvider));
    if (next == null) return stop();
    _moveTo(next, isAutomatic: true);
    // The engine keeps playing from one verse to the next.
    if (next == _loaded && !resume) {
      await _engine.seek(Duration.zero);
      await _engine.play();
    } else {
      await _load(next, play: true);
    }
  }

  Future<void> _load(Verse verse, {required bool play}) async {
    final id = ++_loadId;
    _cancelTimer();
    _loaded = null;
    state = state.copyWith(isActive: true, issue: () => null);

    final reciter = ref.read(reciterProvider);
    final uri = _uriOf(verse, reciter);
    if (uri == null) return _fail(PlaybackIssue.missingRecitation);

    final surah = ref.read(surahNamesProvider)[verse.surah - 1];
    try {
      _loaded = verse;
      await _engine.load(
        uri,
        ClipInfo(
          id: '${reciter.id}/${verse.fileName}',
          title: verse.isBasmalah ? surah : '$surah : ${verse.number}',
          artist: ref.read(localizedNameProvider)(reciter.name),
          album: surah,
        ),
      );
      if (id != _loadId) return;
      if (play) await _engine.play();
      if (id != _loadId) return;
    } on Object {
      if (id == _loadId) await _fail(PlaybackIssue.failure);
      return;
    }
    if (verse.next case final next?) unawaited(_prefetch(next, reciter));
  }

  /// Where to read [verse] from, or null when it is not available.
  Uri? _uriOf(Verse verse, Reciter reciter) {
    if (verse.isBasmalah) {
      return Uri(
        scheme: 'asset',
        path: 'assets/bismillah/${reciter.basmalahFile}',
      );
    }
    final paths = ref.read(pathsProvider);
    for (final file in [
      paths.recitation(reciter, verse),
      paths.cachedRecitation(reciter, verse),
    ]) {
      if (file.existsSync()) return file.uri;
    }
    return ref.read(settingsProvider).streamMissing
        ? reciter.urlOf(verse)
        : null;
  }

  /// Fetches the next verse in advance, to avoid a silence between verses.
  Future<void> _prefetch(Verse verse, Reciter reciter) async {
    final uri = _uriOf(verse, reciter);
    if (uri == null || !uri.isScheme('https')) return;
    try {
      await ref
          .read(fileDownloaderProvider)
          .download(
            uri,
            ref.read(pathsProvider).cachedRecitation(reciter, verse),
          );
    } on Object {
      // The verse is streamed, or the failure reported, when its turn comes.
    }
  }

  Future<void> _fail(PlaybackIssue issue) async {
    await _reset();
    state = state.copyWith(issue: () => issue);
  }

  /// Stops the engine and forgets the current repetition.
  Future<void> _reset() async {
    _cancelTimer();
    _resetStrategy();
    _loadId++;
    _loaded = null;
    state = state.copyWith(isActive: false);
    // `pause` makes sure that the engine does not play what it loads next.
    await _engine.pause();
    await _engine.stop();
  }

  void _unload() {
    _loadId++;
    _loaded = null;
  }

  void _cancelTimer() {
    _nextVerseTimer?.cancel();
    _nextVerseTimer = null;
  }

  void _resetStrategy() {
    _strategy = const ContinuousPlayback();
    state = state.copyWith(repeat: () => null);
  }
}
