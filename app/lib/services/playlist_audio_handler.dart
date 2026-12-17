import 'package:audio_service/audio_service.dart';

import 'playlist_audio_controller.dart';

/// Bridges the playlist controller to the Android media session so playback
/// continues with the screen off, with lock-screen/notification controls.
///
/// The controller stays the single owner of the player; this handler only
/// mirrors its state into [mediaItem]/[playbackState] and forwards transport
/// actions back. When the service is unavailable (desktop/web/tests) the
/// controller keeps working standalone.
class PlaylistAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  PlaylistAudioHandler(this._controller) {
    _controller.addListener(_sync);
    _sync();
  }

  final PlaylistAudioController _controller;

  void _sync() {
    final track = _controller.currentTrack;
    final duration = _controller.duration;
    mediaItem.add(
      track == null
          ? null
          : MediaItem(
            id: track.asset,
            title: track.title,
            duration: duration > Duration.zero ? duration : null,
          ),
    );
    final playing = _controller.isPlaying;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [1],
        playing: playing,
        updatePosition: _controller.position,
        bufferedPosition: _controller.position,
        speed: playing ? _controller.playbackSpeed : 0.0,
        processingState:
            playing ? AudioProcessingState.ready : AudioProcessingState.idle,
      ),
    );
  }

  @override
  Future<void> play() async {
    if (!_controller.isPlaying) await _controller.playPause();
  }

  @override
  Future<void> pause() async {
    if (_controller.isPlaying) await _controller.playPause();
  }

  @override
  Future<void> seek(Duration position) => _controller.seek(position);

  @override
  Future<void> skipToNext() => _controller.next();

  @override
  Future<void> skipToPrevious() => _controller.previous();

  @override
  Future<void> stop() async {
    await _controller.stop();
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    await _controller.stop();
    return super.onTaskRemoved();
  }
}
