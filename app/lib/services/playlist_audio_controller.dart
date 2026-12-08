import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'audio_service.dart';

/// One playable phrase in a street-kit deck.
class PlaylistTrack {
  final String title;
  final String asset;

  const PlaylistTrack({required this.title, required this.asset});

  factory PlaylistTrack.es(String text) => PlaylistTrack(
    title: text,
    asset: 'assets/audio/${AudioService.audioKey(text, 'es')}',
  );
}

enum RepeatMode { off, all, one }

/// Playlist playback for the street kit, driven by the VLC-style bar.
///
/// Owns a second [AudioPlayer] so the single-clip [AudioService] keeps its
/// repeat-count behaviour. The two pause each other: starting a one-off clip
/// calls [pause], and starting the playlist stops the one-off player.
class PlaylistAudioController extends ChangeNotifier {
  PlaylistAudioController() {
    AudioService.addInterrupter(_pauseFromOtherAudio);
  }

  static final PlaylistAudioController instance = PlaylistAudioController();

  AudioPlayer? _player;
  final List<StreamSubscription<dynamic>> _subs = [];

  List<PlaylistTrack> _tracks = const [];
  int _index = 0;
  bool _sourceLoaded = false;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  double _volume = 1.0;
  double _lastVolume = 1.0;
  bool _muted = false;
  RepeatMode _repeat = RepeatMode.off;
  bool _shuffle = false;

  List<PlaylistTrack> get tracks => _tracks;
  int get index => _index;
  bool get isPlaying => _playing;
  Duration get position => _position;
  Duration get duration => _duration;
  double get volume => _muted ? 0 : _volume;
  bool get muted => _muted;
  RepeatMode get repeat => _repeat;
  bool get shuffle => _shuffle;
  PlaylistTrack? get currentTrack =>
      _tracks.isEmpty ? null : _tracks[_index.clamp(0, _tracks.length - 1)];

  AudioPlayer get _audioPlayer {
    final existing = _player;
    if (existing != null) return existing;
    final p = AudioPlayer();
    _subs.add(
      p.playerStateStream.listen((state) {
        if (_playing != state.playing) {
          _playing = state.playing;
          notifyListeners();
        }
      }),
    );
    _subs.add(
      p.positionStream.listen((value) {
        _position = value;
        notifyListeners();
      }),
    );
    _subs.add(
      p.durationStream.listen((value) {
        _duration = value ?? Duration.zero;
        notifyListeners();
      }),
    );
    _subs.add(
      p.currentIndexStream.listen((value) {
        if (value != null && value != _index) {
          _index = value;
          notifyListeners();
        }
      }),
    );
    _player = p;
    return p;
  }

  LoopMode get _loopMode {
    if (_repeat == RepeatMode.one) return LoopMode.one;
    if (_repeat == RepeatMode.all) return LoopMode.all;
    return LoopMode.off;
  }

  Future<void> load(
    List<PlaylistTrack> tracks, {
    int index = 0,
    bool autoplay = false,
  }) async {
    _tracks = List.unmodifiable(tracks);
    _index = _tracks.isEmpty ? 0 : index.clamp(0, _tracks.length - 1);
    _sourceLoaded = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    _playing = false;
    final p = _player;
    if (p != null) {
      try {
        await p.stop();
      } catch (_) {
        // A stopped player is already in the desired state.
      }
    }
    notifyListeners();
    if (autoplay && _tracks.isNotEmpty) await playPause();
  }

  Future<void> playPause() async {
    if (_tracks.isEmpty) return;
    await AudioService.instance.stop();
    final p = _audioPlayer;
    if (_playing) {
      await p.pause();
      return;
    }
    if (!_sourceLoaded && !await _loadSource(p)) return;
    if (p.processingState == ProcessingState.completed) {
      await p.seek(Duration.zero);
    }
    unawaited(p.play());
  }

  Future<bool> _loadSource(AudioPlayer p) async {
    try {
      await p.setAudioSource(
        ConcatenatingAudioSource(
          children: [
            for (final track in _tracks) AudioSource.asset(track.asset),
          ],
        ),
        initialIndex: _index,
        initialPosition: Duration.zero,
        preload: false,
      );
      await p.setLoopMode(_loopMode);
      await p.setShuffleModeEnabled(_shuffle);
      await p.setVolume(_muted ? 0 : _volume);
      _sourceLoaded = true;
      return true;
    } catch (error) {
      debugPrint('PlaylistAudioController: failed to load deck: $error');
      _sourceLoaded = false;
      notifyListeners();
      return false;
    }
  }

  /// Stops where it is, keeping the current phrase selected.
  Future<void> stop() async {
    final p = _player;
    _position = Duration.zero;
    if (p != null) {
      try {
        await p.pause();
        await p.seek(Duration.zero);
      } catch (error) {
        debugPrint('PlaylistAudioController: stop failed: $error');
      }
    }
    notifyListeners();
  }

  Future<void> next() async {
    if (_tracks.isEmpty) return;
    final p = _player;
    if (p != null && _sourceLoaded) {
      await p.seekToNext();
      return;
    }
    if (_index < _tracks.length - 1) {
      _index++;
    } else if (_repeat == RepeatMode.all) {
      _index = 0;
    }
    _position = Duration.zero;
    notifyListeners();
  }

  Future<void> previous() async {
    if (_tracks.isEmpty) return;
    final p = _player;
    if (p != null && _sourceLoaded) {
      await p.seekToPrevious();
      return;
    }
    if (_index > 0) {
      _index--;
    } else if (_repeat == RepeatMode.all) {
      _index = _tracks.length - 1;
    }
    _position = Duration.zero;
    notifyListeners();
  }

  Future<void> seek(Duration target) async {
    _position = target;
    notifyListeners();
    final p = _player;
    if (p != null && _sourceLoaded) {
      try {
        await p.seek(target);
      } catch (error) {
        debugPrint('PlaylistAudioController: seek failed: $error');
      }
    }
  }

  void setVolume(double value) {
    final level = value.clamp(0.0, 1.0);
    if (level > 0) {
      _volume = level;
      _lastVolume = level;
      _muted = false;
    } else {
      _muted = true;
    }
    unawaited(_player?.setVolume(level) ?? Future<void>.value());
    notifyListeners();
  }

  void toggleMute() {
    if (_muted) {
      _muted = false;
      _volume = _lastVolume <= 0 ? 1.0 : _lastVolume;
    } else {
      _lastVolume = _volume <= 0 ? 1.0 : _volume;
      _muted = true;
    }
    unawaited(_player?.setVolume(_muted ? 0 : _volume) ?? Future<void>.value());
    notifyListeners();
  }

  void cycleRepeat() {
    _repeat = RepeatMode.values[(_repeat.index + 1) % RepeatMode.values.length];
    unawaited(_player?.setLoopMode(_loopMode) ?? Future<void>.value());
    notifyListeners();
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    unawaited(_player?.setShuffleModeEnabled(_shuffle) ?? Future<void>.value());
    notifyListeners();
  }

  void _pauseFromOtherAudio() {
    final p = _player;
    if (p != null && p.playing) unawaited(p.pause());
  }
}

/// `m:ss`, or `h:mm:ss` for long tracks.
String formatPlayerTime(Duration value) {
  final total = value.inSeconds < 0 ? 0 : value.inSeconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = total % 60;
  final tail =
      '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  return hours > 0
      ? '$hours:$tail'
      : '$minutes:${seconds.toString().padLeft(2, '0')}';
}
