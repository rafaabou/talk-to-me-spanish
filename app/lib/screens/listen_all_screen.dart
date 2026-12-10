import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';
import '../services/playlist_audio_controller.dart';
import '../services/sentence_listening_service.dart';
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
    if (current != _currentSentence.value) {
      _currentSentence.value = current;
    }
  }

  Future<void> _load() async {
    final all = await SentenceListeningRepository.instance.load();
    if (!mounted) return;
    setState(() => _all = all);
  }

  List<SentencePair> get _filtered =>
      _all == null ? const [] : sentencesForLevel(_all!, _level);

  Future<void> _start([int fromSentence = 0]) async {
    final repeats = context.read<AppState>().repeat;
    final controller = PlaylistAudioController.instance;
    final perSentence = sentencePatternLength(repeats);
    await controller.loadQueue(
      buildSentencePlaylist(_filtered, repeats: repeats),
      groupSize: perSentence,
      index: fromSentence * perSentence,
      autoplay: true,
    );
    if (!mounted) return;
    _currentSentence.value = fromSentence;
    setState(() {
      _tracksPerSentence = perSentence;
      _started = true;
    });
  }

  void _setLevel(String? level) {
    unawaited(PlaylistAudioController.instance.stop());
    _currentSentence.value = -1;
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
                                              'English once, then Portuguese '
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
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        '${uiText(lang, ar: '${filtered.length} جملة', es: '${filtered.length} frases', other: '${filtered.length} sentences')}'
                                        ' · ${state.repeat}×',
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
                                title: Text(sentence.es),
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
                                        : null,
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
