import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talk_to_me_spanish/services/playlist_audio_controller.dart';
import 'package:talk_to_me_spanish/services/playlist_audio_handler.dart';

/// Records transport calls instead of touching a real player.
class _FakeController extends PlaylistAudioController {
  int playPauseCalls = 0;
  int nextCalls = 0;
  int previousCalls = 0;
  Duration? lastSeek;
  bool fakePlaying = false;

  @override
  bool get isPlaying => fakePlaying;

  @override
  Future<void> playPause() async {
    playPauseCalls++;
    fakePlaying = !fakePlaying;
    notifyListeners();
  }

  @override
  Future<void> seek(Duration target) async => lastSeek = target;

  @override
  Future<void> next() async => nextCalls++;

  @override
  Future<void> previous() async => previousCalls++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('play and pause forward to the controller only when needed', () async {
    final controller = _FakeController();
    final handler = PlaylistAudioHandler(controller);

    await handler.pause(); // already paused: no-op
    expect(controller.playPauseCalls, 0);

    await handler.play();
    expect(controller.playPauseCalls, 1);
    expect(controller.isPlaying, isTrue);

    await handler.play(); // already playing: no-op
    expect(controller.playPauseCalls, 1);

    await handler.pause();
    expect(controller.playPauseCalls, 2);
    expect(controller.isPlaying, isFalse);
  });

  test('seek and skips forward to the controller', () async {
    final controller = _FakeController();
    final handler = PlaylistAudioHandler(controller);

    await handler.seek(const Duration(seconds: 5));
    await handler.skipToNext();
    await handler.skipToPrevious();

    expect(controller.lastSeek, const Duration(seconds: 5));
    expect(controller.nextCalls, 1);
    expect(controller.previousCalls, 1);
  });

  test('media item and controls mirror the current track', () async {
    final controller = PlaylistAudioController();
    final handler = PlaylistAudioHandler(controller);

    await controller.load([PlaylistTrack.es('um'), PlaylistTrack.es('dois')]);

    expect(handler.mediaItem.valueOrNull?.title, 'um');
    expect(handler.mediaItem.valueOrNull?.id, contains('assets/audio/es_'));
    final state = handler.playbackState.value;
    expect(state.controls, contains(MediaControl.play));
    expect(state.playing, isFalse);
  });
}
