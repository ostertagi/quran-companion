import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import 'audio_engine.dart';

/// Plays recitations with just_audio, and keeps them playing in the background
/// with a media notification.
class JustAudioEngine implements AudioEngine {
  JustAudioEngine._(this._player, this._handler);

  static Future<JustAudioEngine> init({required String channelName}) async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    final player = AudioPlayer();
    final handler = await AudioService.init(
      builder: () => _RecitationAudioHandler(player),
      config: AudioServiceConfig(
        androidNotificationChannelId:
            'io.github.ostertagi.qurancompanion.recitation',
        androidNotificationChannelName: channelName,
        androidNotificationIcon: 'drawable/ic_notification',
        androidNotificationOngoing: true,
      ),
    );
    return JustAudioEngine._(player, handler);
  }

  final AudioPlayer _player;
  final _RecitationAudioHandler _handler;

  @override
  bool get isPlaying => _player.playing;

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Stream<bool> get bufferingStream => _player.processingStateStream
      .map(
        (state) =>
            state == ProcessingState.loading ||
            state == ProcessingState.buffering,
      )
      .distinct();

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration?> get durationStream => _player.durationStream;

  @override
  Stream<void> get completedStream => _player.processingStateStream.where(
    (state) => state == ProcessingState.completed,
  );

  @override
  Stream<Object> get errorStream => _player.errorStream;

  @override
  set remoteControls(RemoteControls controls) => _handler.controls = controls;

  @override
  Future<void> load(Uri uri, ClipInfo info) async {
    final item = MediaItem(
      id: info.id,
      title: info.title,
      artist: info.artist,
      album: info.album,
    );
    _handler.mediaItem.add(item);
    final duration = await _player.setAudioSource(
      uri.isScheme('asset')
          ? AudioSource.asset(uri.path)
          : AudioSource.uri(uri),
    );
    if (_handler.mediaItem.value == item) {
      _handler.mediaItem.add(item.copyWith(duration: duration));
    }
  }

  @override
  Future<void> play() async {
    // The future of `play` completes when the clip ends, not when it starts.
    _player.play().ignore();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);
}

/// Connects the player to the media session of the system.
class _RecitationAudioHandler extends BaseAudioHandler {
  _RecitationAudioHandler(this._player) {
    _player.playbackEventStream.listen(
      (_) => _broadcastState(),
      onError: (Object _) {},
    );
    _player.playingStream.listen((_) => _broadcastState());
  }

  final AudioPlayer _player;
  RemoteControls? controls;

  @override
  Future<void> play() async => controls?.play();

  @override
  Future<void> pause() async => controls?.pause();

  @override
  Future<void> stop() async => controls?.stop();

  @override
  Future<void> skipToNext() async => controls?.next();

  @override
  Future<void> skipToPrevious() async => controls?.previous();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> onTaskRemoved() async {
    if (!_player.playing) await stop();
  }

  void _broadcastState() {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 3],
        processingState: switch (_player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          // Another verse follows a completed one, so the system must not
          // consider the recitation as finished.
          ProcessingState.ready ||
          ProcessingState.completed => AudioProcessingState.ready,
        },
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
      ),
    );
  }
}
