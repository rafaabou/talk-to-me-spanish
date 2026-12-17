import 'dart:async';
import 'dart:math' as math;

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

  factory PlaylistTrack.en(String text) => PlaylistTrack(
    title: text,
    asset: 'assets/audio/${AudioService.audioKey(text, 'en')}',
  );
}

enum RepeatMode { off, all, one }

enum SleepMode { off, minutes, endOfSentence }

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
  bool _queueMode = false;
  int _groupSize = 0;
  int _groupStart = 0;
  bool _advancing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  double _volume = 1.0;
  double _lastVolume = 1.0;
  bool _muted = false;
  RepeatMode _repeat = RepeatMode.off;
  bool _shuffle = false;
  final math.Random _random = math.Random();

  double _speed = 1.0;
  SleepMode _sleepMode = SleepMode.off;
  int _sleepMinutes = 15;
  Timer? _sleepTimer;
  int? _sleepBaseIndex;

  List<PlaylistTrack> get tracks => _tracks;
  int get index => _index;
  bool get isPlaying => _playing;
  Duration get position => _position;
  Duration get duration => _duration;
  double get volume => _muted ? 0 : _volume;
  bool get muted => _muted;
  RepeatMode get repeat => _repeat;
  bool get shuffle => _shuffle;
  double get playbackSpeed => _speed;
  SleepMode get sleepMode => _sleepMode;
  int get sleepMinutes => _sleepMinutes;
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
        if (value == _position) return;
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
        if (value == null || _tracks.isEmpty) return;
        final flat = _queueMode ? _groupStart + value : value;
        final next = flat.clamp(0, _tracks.length - 1);
        if (next != _index) {
          _index = next;
          if (_sleepMode == SleepMode.endOfSentence &&
              _sleepBaseIndex != null &&
              next != _sleepBaseIndex) {
            _fireSleepTimer();
          } else {
            notifyListeners();
          }
        }
      }),
    );
    _subs.add(
      p.processingStateStream.listen((state) {
        if (state == ProcessingState.completed) {
          unawaited(_onGroupComplete());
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
    _queueMode = false;
    _groupSize = 0;
    await _prepareLoad(tracks, index);
    if (autoplay && _tracks.isNotEmpty) await playPause();
  }

  /// Like [load], but only a mini-playlist of [groupSize] tracks is handed to
  /// the native player at a time, continuing with the next group when it ends.
  /// Sentence listening uses this so 1,803 sentences never require building one
  /// playlist with tens of thousands of entries before the first sound.
  Future<void> loadQueue(
    List<PlaylistTrack> tracks, {
    required int groupSize,
    int index = 0,
    bool autoplay = false,
  }) async {
    assert(groupSize > 0);
    _queueMode = true;
    _groupSize = groupSize;
    await _prepareLoad(tracks, index);
    if (autoplay && _tracks.isNotEmpty) await playPause();
  }

  Future<void> _prepareLoad(List<PlaylistTrack> tracks, int index) async {
    _tracks = List.unmodifiable(tracks);
    _index = _tracks.isEmpty ? 0 : index.clamp(0, _tracks.length - 1);
    _groupStart =
        _queueMode && _tracks.isNotEmpty
            ? (_index ~/ _groupSize) * _groupSize
            : 0;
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
      final tracks =
          _queueMode
              ? _tracks.sublist(
                _groupStart,
                math.min(_groupStart + _groupSize, _tracks.length),
              )
              : _tracks;
      await p.setAudioSource(
        ConcatenatingAudioSource(
          children: [
            for (final track in tracks) AudioSource.asset(track.asset),
          ],
        ),
        initialIndex: _queueMode ? _index - _groupStart : _index,
        initialPosition: Duration.zero,
        preload: false,
      );
      await p.setLoopMode(_queueMode ? LoopMode.off : _loopMode);
      await p.setShuffleModeEnabled(_queueMode ? false : _shuffle);
      await p.setVolume(_muted ? 0 : _volume);
      await p.setSpeed(_speed);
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
    if (_queueMode) {
      if (_shuffle) {
        await _jumpTo(_randomGroupStart());
      } else if (_index < _tracks.length - 1) {
        await _jumpTo(_index + 1);
      } else if (_repeat == RepeatMode.all) {
        await _jumpTo(0);
      }
      return;
    }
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
    if (_queueMode) {
      if (_index > 0) {
        await _jumpTo(_index - 1);
      } else if (_repeat == RepeatMode.all) {
        await _jumpTo(_tracks.length - 1);
      }
      return;
    }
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

  /// Moves to [target] in the flattened queue, reloading only when the target
  /// belongs to another group.
  Future<void> _jumpTo(int target) async {
    final p = _player;
    final sameGroup =
        _queueMode &&
        target >= _groupStart &&
        target < _groupStart + _groupSize;
    _index = target;
    _sourceLoaded = false;
    _position = Duration.zero;
    if (sameGroup && p != null) {
      try {
        await p.seek(Duration.zero, index: target - _groupStart);
        _sourceLoaded = true;
        notifyListeners();
        return;
      } catch (error) {
        debugPrint('PlaylistAudioController: seek failed: $error');
      }
    }
    if (_queueMode) _groupStart = (target ~/ _groupSize) * _groupSize;
    notifyListeners();
    if (p != null && await _loadSource(p)) unawaited(p.play());
  }

  /// Queue mode only: the current group reached its end, so follow the repeat
  /// and shuffle settings (loop the sentence, jump to a random one, continue,
  /// or stop at the end of the queue).
  Future<void> _onGroupComplete() async {
    if (!_queueMode || _advancing) return;
    _advancing = true;
    try {
      if (_sleepMode == SleepMode.endOfSentence) {
        _fireSleepTimer();
      } else if (_repeat == RepeatMode.one) {
        await _replayGroup();
      } else if (_shuffle) {
        await _jumpTo(_randomGroupStart());
      } else {
        final next = _groupStart + _groupSize;
        if (next < _tracks.length) {
          await _jumpTo(next);
        } else if (_repeat == RepeatMode.all) {
          await _jumpTo(0);
        } else {
          _playing = false;
          notifyListeners();
        }
      }
    } finally {
      _advancing = false;
    }
  }

  /// Restarts the current group from its first clip.
  Future<void> _replayGroup() async {
    final p = _player;
    _index = _groupStart;
    _position = Duration.zero;
    notifyListeners();
    if (p == null) return;
    try {
      await p.seek(Duration.zero, index: 0);
      unawaited(p.play());
    } catch (error) {
      debugPrint('PlaylistAudioController: replay failed: $error');
    }
  }

  /// Start of a random group other than the current one.
  int _randomGroupStart() {
    final groups = _tracks.length ~/ _groupSize;
    if (groups <= 1) return _groupStart;
    final current = _groupStart ~/ _groupSize;
    final pick = _random.nextInt(groups - 1);
    return (pick >= current ? pick + 1 : pick) * _groupSize;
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
    // Queue mode implements its own looping over whole sentence groups, so the
    // native player must not loop the single clip it holds.
    if (!_queueMode) {
      unawaited(_player?.setLoopMode(_loopMode) ?? Future<void>.value());
    }
    notifyListeners();
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    if (_queueMode) {
      // Jump to a random sentence right away so the new pick is heard and
      // shown immediately, not only when the current sentence ends.
      // (Queue mode shuffles whole sentences itself; shuffling one group's
      // clips would break the English/Portuguese pattern.)
      if (_shuffle) unawaited(_jumpTo(_randomGroupStart()));
    } else {
      unawaited(
        _player?.setShuffleModeEnabled(_shuffle) ?? Future<void>.value(),
      );
    }
    notifyListeners();
  }

  static const _speedSteps = [1.0, 1.25, 1.5, 0.75];

  void cycleSpeed() {
    final i = _speedSteps.indexOf(_speed);
    _speed = _speedSteps[(i + 1) % _speedSteps.length];
    unawaited(_player?.setSpeed(_speed) ?? Future<void>.value());
    notifyListeners();
  }

  /// Cycles off -> 15 -> 30 -> 45 minutes -> end of sentence -> off.
  void cycleSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    switch (_sleepMode) {
      case SleepMode.off:
        _sleepMode = SleepMode.minutes;
        _sleepMinutes = 15;
        _sleepTimer = Timer(const Duration(minutes: 15), _fireSleepTimer);
      case SleepMode.minutes:
        if (_sleepMinutes < 45) {
          _sleepMinutes += 15;
          _sleepTimer = Timer(
            Duration(minutes: _sleepMinutes),
            _fireSleepTimer,
          );
        } else {
          _sleepMode = SleepMode.endOfSentence;
          _sleepBaseIndex = _index;
        }
      case SleepMode.endOfSentence:
        _sleepMode = SleepMode.off;
        _sleepBaseIndex = null;
    }
    notifyListeners();
  }

  void _fireSleepTimer() {
    _sleepTimer = null;
    _sleepMode = SleepMode.off;
    _sleepBaseIndex = null;
    final p = _player;
    if (p != null && _playing) unawaited(p.pause());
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
