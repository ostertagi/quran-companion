import 'package:flutter/foundation.dart';

/// What the system displays about the recited verse.
@immutable
class ClipInfo {
  const ClipInfo({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
}

/// Plays one audio clip at a time.
///
/// It isolates the playback logic from the audio plugins, which do not work in
/// tests.
abstract interface class AudioEngine {
  /// Whether the engine plays, or will play as soon as a clip is loaded.
  bool get isPlaying;
  Stream<bool> get playingStream;
  Stream<bool> get bufferingStream;
  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;

  /// Emits when the current clip reaches its end.
  Stream<void> get completedStream;

  /// Emits when the current clip fails while it is playing.
  Stream<Object> get errorStream;

  /// Loads the clip at [uri], which can have an `asset` scheme.
  Future<void> load(Uri uri, ClipInfo info);

  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);

  /// What the buttons of the notification or of a headset act on.
  set remoteControls(RemoteControls controls);
}

abstract interface class RemoteControls {
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> next();
  Future<void> previous();
}
