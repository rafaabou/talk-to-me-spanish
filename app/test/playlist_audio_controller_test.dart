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

  test('queue mode pages a flat list without loading it all', () async {
    final controller = PlaylistAudioController();
    final tracks = [for (var i = 0; i < 30; i++) PlaylistTrack.es('f$i')];

    await controller.loadQueue(tracks, groupSize: 10, index: 12);
    expect(controller.index, 12);
    expect(controller.currentTrack?.title, 'f12');

    await controller.next();
    expect(controller.index, 13);

    await controller.loadQueue(tracks, groupSize: 10, index: 19);
    await controller.next();
    expect(controller.index, 20); // crosses into the next group
    await controller.next();
    expect(controller.index, 21);
    await controller.previous();
    expect(controller.index, 20);
    await controller.previous();
    expect(controller.index, 19);
  });

  test('queue mode stops at the end and wraps with repeat all', () async {
    final controller = PlaylistAudioController();
    final tracks = [for (var i = 0; i < 30; i++) PlaylistTrack.es('f$i')];
    await controller.loadQueue(tracks, groupSize: 10, index: 29);

    await controller.next();
    expect(controller.index, 29);
    controller.cycleRepeat();
    await controller.next();
    expect(controller.index, 0);
    await controller.previous();
    expect(controller.index, 29);
  });

  test('load after loadQueue returns to plain playlist behaviour', () async {
    final controller = PlaylistAudioController();
    await controller.loadQueue(
      [for (var i = 0; i < 10; i++) PlaylistTrack.es('q$i')],
      groupSize: 5,
      index: 4,
    );
    await controller.load([PlaylistTrack.es('a'), PlaylistTrack.es('b')]);
    await controller.next();
    expect(controller.index, 1);
  });

  test('speed cycles through 1, 1.25, 1.5 and 0.75', () {
    final controller = PlaylistAudioController();
    expect(controller.playbackSpeed, 1.0);
    controller.cycleSpeed();
    expect(controller.playbackSpeed, 1.25);
    controller.cycleSpeed();
    expect(controller.playbackSpeed, 1.5);
    controller.cycleSpeed();
    expect(controller.playbackSpeed, 0.75);
    controller.cycleSpeed();
    expect(controller.playbackSpeed, 1.0);
  });

  test('sleep timer cycles off, minutes, end of sentence, off', () async {
    final controller = PlaylistAudioController();
    await controller.load([PlaylistTrack.es('uno')]);
    expect(controller.sleepMode, SleepMode.off);

    controller.cycleSleepTimer();
    expect(controller.sleepMode, SleepMode.minutes);
    expect(controller.sleepMinutes, 15);
    controller.cycleSleepTimer();
    expect(controller.sleepMinutes, 30);
    controller.cycleSleepTimer();
    expect(controller.sleepMinutes, 45);
    controller.cycleSleepTimer();
    expect(controller.sleepMode, SleepMode.endOfSentence);
    controller.cycleSleepTimer();
    expect(controller.sleepMode, SleepMode.off);
  });

  test('enabling shuffle in queue mode jumps to a random sentence', () async {
    final controller = PlaylistAudioController();
    final tracks = [for (var i = 0; i < 30; i++) PlaylistTrack.es('f$i')];
    await controller.loadQueue(tracks, groupSize: 10, index: 0);
    controller.toggleShuffle();
    expect(controller.shuffle, isTrue);
    expect(controller.index, isNot(0));
    expect(controller.index % 10, 0);
  });
}
