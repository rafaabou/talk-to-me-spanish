import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_state.dart';
import '../services/playlist_audio_controller.dart';
import '../services/progress_service.dart';
import '../services/sentence_listening_service.dart';
import 'dictation_screen.dart';
import '../services/ui_text.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/vlc_player_bar.dart';

const _levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

/// Plays every sentence of the course with the English audio first, the
/// Spanish sentence repeated N times (English again half-way) and the
/// English sentence once more at the end. The list shows each phrase; tap one
/// to start from it.
class ListenAllScreen extends StatefulWidget {
  const ListenAllScreen({super.key});

  @override
  State<ListenAllScreen> createState() => _ListenAllScreenState();
}

class _ListenAllScreenState extends State<ListenAllScreen> {
  List<SentencePair>? _all;
  String? _level;
  bool _started = false;
  int _tracksPerSentence = 0;

  /// Sentence currently playing. The list and pinned card rebuild only when
  /// this changes — not on every player position tick, which made scrolling
  /// jank while audio played.
  final ValueNotifier<int> _currentSentence = ValueNotifier<int>(-1);

  /// Replay counts per sentence key (persisted), known-sentence keys, and
  /// the resume point saved when the playing sentence last changed.
  Map<String, int> _replayCounts = {};
  Set<String> _known = {};
  int _resumeIndex = 0;
  String? _resumeKey;
  int _lastTrackIndex = -1;

  static String _keyOf(SentencePair s) => '${s.level}|${s.es}';

  @override
  void initState() {
    super.initState();
    PlaylistAudioController.instance.addListener(_onControllerChanged);
    _load();
  }

  void _onControllerChanged() {
    if (!_started || _tracksPerSentence == 0) return;
    final controller = PlaylistAudioController.instance;
    if (controller.tracks.isEmpty) return;
    final current = controller.index ~/ _tracksPerSentence;
    if (controller.index < _lastTrackIndex) {
      _recordReplay(current); // moved backwards: Previous pressed
    }
    _lastTrackIndex = controller.index;
    if (current != _currentSentence.value) {
      _currentSentence.value = current;
      _saveResume(current);
    }
  }

  Future<void> _load() async {
    final all = await SentenceListeningRepository.instance.load();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final counts = <String, int>{};
    final countsRaw = prefs.getString('listen_replay_counts');
    if (countsRaw != null) {
      try {
        final decoded = jsonDecode(countsRaw) as Map<String, dynamic>;
        counts.addAll(decoded.map((k, v) => MapEntry(k, (v as num).toInt())));
      } catch (_) {
        // Corrupted counts are not worth crashing the screen over.
      }
    }
    final known = (prefs.getStringList('listen_known') ?? const []).toSet();
    setState(() {
      _all = all;
      _replayCounts = counts;
      _known = known;
    });
    final resumeRaw = prefs.getString('listen_resume');
    if (resumeRaw == null) return;
    try {
      final resume = jsonDecode(resumeRaw) as Map<String, dynamic>;
      final level = resume['level'] as String?;
      final key = resume['key'] as String?;
      if (key == null) return;
      final list =
          level == '★'
              ? all.where((s) => (counts[_keyOf(s)] ?? 0) >= 3).toList()
              : sentencesForLevel(all, level);
      final idx = list.indexWhere((s) => _keyOf(s) == key);
      if (idx < 0 || !mounted) return;
      setState(() {
        _level = level;
        _resumeKey = key;
        _resumeIndex = idx;
      });
    } catch (_) {
      // A stale resume point just means starting from the first sentence.
    }
  }

  List<SentencePair> get _filtered {
    final all = _all;
    if (all == null) return const [];
    if (_level == '★') {
      return all.where((s) => (_replayCounts[_keyOf(s)] ?? 0) >= 3).toList();
    }
    return sentencesForLevel(all, _level);
  }

  Future<void> _start([int? fromSentence]) async {
    final filtered = _filtered;
    if (filtered.isEmpty) return;
    var start = fromSentence ?? 0;
    if (fromSentence == null &&
        _resumeKey != null &&
        _resumeIndex < filtered.length &&
        _keyOf(filtered[_resumeIndex]) == _resumeKey) {
      start = _resumeIndex;
    }
    start = start.clamp(0, filtered.length - 1);
    if (_started && fromSentence != null) _recordReplay(fromSentence);
    final repeats = context.read<AppState>().repeat;
    final controller = PlaylistAudioController.instance;
    final perSentence = sentencePatternLength(repeats);
    await controller.loadQueue(
      buildSentencePlaylist(filtered, repeats: repeats),
      groupSize: perSentence,
      index: start * perSentence,
      autoplay: true,
    );
    if (!mounted) return;
    _currentSentence.value = start;
    _lastTrackIndex = start * perSentence;
    setState(() {
      _tracksPerSentence = perSentence;
      _started = true;
    });
  }

  void _startRandom() {
    final filtered = _filtered;
    if (filtered.length < 2) {
      _start();
      return;
    }
    var index = Random().nextInt(filtered.length);
    if (index == _currentSentence.value) {
      index = (index + 1) % filtered.length;
    }
    _start(index);
  }

  void _recordReplay(int sentenceIndex) {
    if (_level == '★') return;
    final filtered = _filtered;
    if (sentenceIndex < 0 || sentenceIndex >= filtered.length) return;
    final sentence = filtered[sentenceIndex];
    final key = _keyOf(sentence);
    final count = (_replayCounts[key] ?? 0) + 1;
    if (mounted) setState(() => _replayCounts[key] = count);
    unawaited(_persistCounts());
    if (count >= 3) {
      unawaited(
        ProgressService.instance.addCustomCardToReview(
          difficultSentenceKey(sentence),
        ),
      );
    }
  }

  Future<void> _persistCounts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('listen_replay_counts', jsonEncode(_replayCounts));
  }

  void _saveResume(int sentenceIndex) {
    if (_level == '★') return;
    final filtered = _filtered;
    if (sentenceIndex < 0 || sentenceIndex >= filtered.length) return;
    final sentence = filtered[sentenceIndex];
    _resumeIndex = sentenceIndex;
    _resumeKey = _keyOf(sentence);
    unawaited(_persistResume(sentence));
  }

  Future<void> _persistResume(SentencePair sentence) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'listen_resume',
      jsonEncode({'level': _level, 'key': _keyOf(sentence)}),
    );
  }

  void _toggleKnown(SentencePair sentence) {
    final key = _keyOf(sentence);
    setState(() {
      if (!_known.remove(key)) _known.add(key);
    });
    unawaited(_persistKnown());
  }

  Future<void> _persistKnown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('listen_known', _known.toList());
  }

  /// Concatenates the English + Spanish clips of the current filter into
  /// one audio file and shares it. On-device there is no MP3 encoder, so the
  /// file is a single .opus stream (plays in VLC and most players).
  Future<void> _exportAudio() async {
    final filtered = _filtered;
    final lang = context.read<AppState>().lang;
    final messenger = ScaffoldMessenger.of(context);
    if (filtered.length > 400) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            uiText(
              lang,
              ar: 'اختر مستوى واحداً للتصدير',
              es: 'Elige un nivel (A1–C2) para exportar',
              other: 'Choose one level (A1–C2) to export',
            ),
          ),
        ),
      );
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/listen_${_level ?? 'all'}.opus');
    final sink = file.openWrite();
    for (final sentence in filtered) {
      for (final track in [
        PlaylistTrack.en(sentence.en),
        PlaylistTrack.es(sentence.es),
      ]) {
        final data = await rootBundle.load(track.asset);
        sink.add(data.buffer.asUint8List());
      }
    }
    await sink.close();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'audio/ogg',
            name: file.uri.pathSegments.last,
          ),
        ],
      ),
    );
  }

  void _setLevel(String? level) {
    unawaited(PlaylistAudioController.instance.stop());
    _currentSentence.value = -1;
    _lastTrackIndex = -1;
    setState(() {
      _level = level;
      _started = false;
    });
  }

  @override
  void dispose() {
    PlaylistAudioController.instance.removeListener(_onControllerChanged);
    _currentSentence.dispose();
    unawaited(PlaylistAudioController.instance.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final lang = state.lang;
    final all = _all;
    final filtered = _filtered;
    final difficultCount =
        all?.where((s) => (_replayCounts[_keyOf(s)] ?? 0) >= 3).length ?? 0;
    final controller = PlaylistAudioController.instance;
    return AppSelectionArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            uiText(
              lang,
              ar: 'استمع لكل الجمل',
              es: 'Escuchar todas las frases',
              other: 'Listen to every sentence',
            ),
          ),
        ),
        body:
            all == null
                ? const Center(child: CircularProgressIndicator())
                : ValueListenableBuilder<int>(
                  valueListenable: _currentSentence,
                  builder: (context, current, _) {
                    final now =
                        current >= 0 && current < filtered.length
                            ? filtered[current]
                            : null;
                    return Column(
                      children: [
                        if (now != null)
                          Container(
                            width: double.infinity,
                            color:
                                Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${now.level} · ${state.repeat}×',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                                Text(
                                  now.es,
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                Text(
                                  now.en,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  now.ar,
                                  textDirection: TextDirection.rtl,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            itemCount: filtered.length + 1,
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        uiText(
                                          lang,
                                          ar:
                                              'إنجليزية مرة واحدة، ثم البرتغالية بعدد '
                                              'التكرارات، والإنجليزية في المنتصف '
                                              'والنهاية. اضغط أي جملة لتبدأ منها.',
                                          es:
                                              'Inglés una vez, español repetido, '
                                              'inglés a mitad y al final. Toca una '
                                              'frase para empezar desde ella.',
                                          other:
                                              'English once, then Spanish '
                                              'repeated, with English half-way and '
                                              'at the end. Tap a sentence to start '
                                              'from it.',
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          ChoiceChip(
                                            label: Text(
                                              uiText(
                                                lang,
                                                ar: 'الكل',
                                                es: 'Todo',
                                                other: 'All',
                                              ),
                                            ),
                                            selected: _level == null,
                                            onSelected: (_) => _setLevel(null),
                                          ),
                                          for (final level in _levels)
                                            ChoiceChip(
                                              label: Text(level),
                                              selected: _level == level,
                                              onSelected:
                                                  (_) => _setLevel(level),
                                            ),
                                          ChoiceChip(
                                            label: Text(
                                              '${uiText(lang, ar: 'الصعب', es: 'Difíciles', other: 'Difficult')} ($difficultCount)',
                                            ),
                                            selected: _level == '★',
                                            onSelected: (_) => _setLevel('★'),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        '${uiText(lang, ar: '${filtered.length} جملة', es: '${filtered.length} frases', other: '${filtered.length} sentences')}'
                                        ' · ${state.repeat}× · ${filtered.where((s) => _known.contains(_keyOf(s))).length}/${filtered.length} ✓',
                                        style:
                                            Theme.of(
                                              context,
                                            ).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 8),
                                      FilledButton.icon(
                                        onPressed:
                                            filtered.isEmpty
                                                ? null
                                                : () => _start(),
                                        icon: const Icon(Icons.play_arrow),
                                        label: Text(
                                          uiText(
                                            lang,
                                            ar: 'ابدأ الاستماع',
                                            es: 'Escuchar ahora',
                                            other: 'Start listening',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed:
                                                filtered.isEmpty
                                                    ? null
                                                    : () => Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder:
                                                            (_) =>
                                                                DictationScreen(
                                                                  sentences:
                                                                      filtered,
                                                                ),
                                                      ),
                                                    ),
                                            icon: const Icon(Icons.edit_note),
                                            label: Text(
                                              uiText(
                                                lang,
                                                ar: 'إملاء',
                                                es: 'Dictado',
                                                other: 'Dictation',
                                              ),
                                            ),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed:
                                                filtered.isEmpty
                                                    ? null
                                                    : _exportAudio,
                                            icon: const Icon(Icons.share),
                                            label: Text(
                                              uiText(
                                                lang,
                                                ar: 'تصدير الصوت',
                                                es: 'Exportar audio',
                                                other: 'Export audio',
                                              ),
                                            ),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed:
                                                filtered.isEmpty
                                                    ? null
                                                    : _startRandom,
                                            icon: const Icon(Icons.casino),
                                            label: Text(
                                              uiText(
                                                lang,
                                                ar: 'عشوائي',
                                                es: 'Aleatorio',
                                                other: 'Random',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }
                              final sentence = filtered[index - 1];
                              final isCurrent = index - 1 == current;
                              return ListTile(
                                selected: isCurrent,
                                leading: Text(
                                  sentence.level,
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                                title: Text(
                                  sentence.es,
                                  style:
                                      _known.contains(_keyOf(sentence))
                                          ? const TextStyle(
                                            decoration:
                                                TextDecoration.lineThrough,
                                          )
                                          : null,
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(sentence.en),
                                    if (sentence.ar.isNotEmpty)
                                      Text(
                                        sentence.ar,
                                        textDirection: TextDirection.rtl,
                                      ),
                                  ],
                                ),
                                trailing:
                                    isCurrent
                                        ? Icon(
                                          Icons.graphic_eq,
                                          color:
                                              Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                        )
                                        : IconButton(
                                          icon: Icon(
                                            _known.contains(_keyOf(sentence))
                                                ? Icons.check_circle
                                                : Icons.radio_button_unchecked,
                                          ),
                                          tooltip: uiText(
                                            lang,
                                            ar: 'تعلمتها',
                                            es: 'Aprendida',
                                            other: 'Learned',
                                          ),
                                          onPressed:
                                              () => _toggleKnown(sentence),
                                        ),
                                onTap: () => _start(index - 1),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
        bottomNavigationBar:
            _started ? VlcPlayerBar(controller: controller, lang: lang) : null,
      ),
    );
  }
}
