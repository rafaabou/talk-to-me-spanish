import 'package:flutter_test/flutter_test.dart';
import 'package:talk_to_me_spanish/services/playlist_audio_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('formats elapsed and total time', () {
    expect(formatPlayerTime(Duration.zero), '0:00');
    expect(formatPlayerTime(const Duration(seconds: 65)), '1:05');
    expect(formatPlayerTime(const Duration(seconds: 3661)), '1:01:01');
    expect(formatPlayerTime(const Duration(seconds: -5)), '0:00');
  });

  test('load selects the requested track and clamps bad indexes', () async {
    final controller = PlaylistAudioController();
    final tracks = [PlaylistTrack.es('uno'), PlaylistTrack.es('dos')];

    await controller.load(tracks, index: 5);
    expect(controller.index, 1);
    expect(controller.currentTrack?.title, 'dos');

    await controller.load(tracks, index: -3);
    expect(controller.index, 0);
    expect(controller.currentTrack?.title, 'uno');

    await controller.load(const []);
    expect(controller.currentTrack, isNull);
  });

  test('next and previous stay inside the deck', () async {
    final controller = PlaylistAudioController();
    await controller.load([PlaylistTrack.es('uno'), PlaylistTrack.es('dos')]);

    await controller.next();
    expect(controller.index, 1);
    await controller.next();
    expect(controller.index, 1);
    await controller.previous();
    expect(controller.index, 0);
    await controller.previous();
    expect(controller.index, 0);
  });

  test('repeat all wraps at the deck edges', () async {
    final controller = PlaylistAudioController();
    await controller.load([PlaylistTrack.es('uno'), PlaylistTrack.es('dos')]);
    controller.cycleRepeat();
    expect(controller.repeat, RepeatMode.all);

    await controller.previous();
    expect(controller.index, 1);
    await controller.next();
    expect(controller.index, 0);
  });

  test('repeat cycles off, all and one', () {
    final controller = PlaylistAudioController();
    expect(controller.repeat, RepeatMode.off);
    controller.cycleRepeat();
    expect(controller.repeat, RepeatMode.all);
    controller.cycleRepeat();
    expect(controller.repeat, RepeatMode.one);
    controller.cycleRepeat();
    expect(controller.repeat, RepeatMode.off);
  });

  test('shuffle toggles', () {
    final controller = PlaylistAudioController();
    expect(controller.shuffle, isFalse);
    controller.toggleShuffle();
    expect(controller.shuffle, isTrue);
    controller.toggleShuffle();
    expect(controller.shuffle, isFalse);
  });

  test('mute keeps and restores the previous volume', () {
    final controller = PlaylistAudioController();
    controller.setVolume(0.4);
    expect(controller.volume, closeTo(0.4, 0.001));
    expect(controller.muted, isFalse);

    controller.toggleMute();
    expect(controller.muted, isTrue);
    expect(controller.volume, 0);

    controller.toggleMute();
    expect(controller.muted, isFalse);
    expect(controller.volume, closeTo(0.4, 0.001));
  });

  test('stop rewinds the displayed position', () async {
    final controller = PlaylistAudioController();
    await controller.load([PlaylistTrack.es('uno')]);
    await controller.seek(const Duration(seconds: 3));
    expect(controller.position, const Duration(seconds: 3));

    await controller.stop();
    expect(controller.position, Duration.zero);
  });
}
