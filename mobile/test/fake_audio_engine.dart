import 'dart:async';

import 'package:quran_companion/audio/audio_engine.dart';

/// An engine whose clips only end when the test says so.
class FakeAudioEngine implements AudioEngine {
  final _playing = StreamController<bool>.broadcast(sync: true);
  final _completed = StreamController<void>.broadcast(sync: true);
  final _errors = StreamController<Object>.broadcast(sync: true);

  final loaded = <Uri>[];
  Object? loadError;
  double speed = 1;
  RemoteControls? controls;

  @override
  bool isPlaying = false;

  void completeClip() => _completed.add(null);
  void failClip() => _errors.add('failure');

  void _setPlaying(bool value) {
    isPlaying = value;
    _playing.add(value);
  }

  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<bool> get bufferingStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Stream<void> get completedStream => _completed.stream;
  @override
  Stream<Object> get errorStream => _errors.stream;

  @override
  Future<void> load(Uri uri, ClipInfo info) async {
    if (loadError case final error?) throw error;
    loaded.add(uri);
  }

  @override
  Future<void> play() async => _setPlaying(true);
  @override
  Future<void> pause() async => _setPlaying(false);
  @override
  Future<void> stop() async => _setPlaying(false);
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setSpeed(double speed) async => this.speed = speed;
  @override
  set remoteControls(RemoteControls controls) => this.controls = controls;
}
