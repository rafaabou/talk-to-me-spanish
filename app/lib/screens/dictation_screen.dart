import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_state.dart';
import '../services/audio_service.dart';
import '../services/sentence_listening_service.dart';
import '../services/ui_text.dart';
import '../widgets/app_selection_area.dart';

/// Normalizes a typed answer for comparison: case, repeated spacing and a
/// final sentence punctuation mark do not matter.
String normalizeDictation(String value) {
  final lowered = value.trim().toLowerCase();
  final spaced = lowered.replaceAll(RegExp(r'\s+'), ' ');
  return spaced.replaceAll(RegExp(r'[.!?]+$'), '').trim();
}

bool dictationMatches(String typed, String expected) =>
    normalizeDictation(typed) == normalizeDictation(expected);

/// Hear a sentence, type what you heard, then check it. A training mode over
/// the same sentence set as Listen-all.
class DictationScreen extends StatefulWidget {
  final List<SentencePair> sentences;

  /// Set false in tests to keep the given order.
  final bool shuffle;

  const DictationScreen({
    super.key,
    required this.sentences,
    this.shuffle = true,
  });

  @override
  State<DictationScreen> createState() => _DictationScreenState();
}

class _DictationScreenState extends State<DictationScreen> {
  late final List<SentencePair> _order;
  final TextEditingController _controller = TextEditingController();
  int _index = 0;
  int _correct = 0;
  int _wrong = 0;
  bool _checked = false;
  bool _wasCorrect = false;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _order = List.of(widget.sentences);
    if (widget.shuffle) _order.shuffle(Random());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  SentencePair? get _current =>
      _order.isEmpty ? null : _order[_index.clamp(0, _order.length - 1)];

  void _play() {
    final sentence = _current;
    if (sentence == null) return;
    unawaited(AudioService.instance.playText(sentence.es, 'es'));
  }

  void _check({bool reveal = false}) {
    if (_checked) return;
    final sentence = _current;
    if (sentence == null) return;
    final correct = !reveal && dictationMatches(_controller.text, sentence.es);
    setState(() {
      _checked = true;
      _revealed = reveal;
      _wasCorrect = correct;
      if (correct) {
        _correct++;
      } else {
        _wrong++;
      }
    });
  }

  void _next() {
    if (_index + 1 >= _order.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _index++;
      _checked = false;
      _wasCorrect = false;
      _revealed = false;
      _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final sentence = _current;
    return AppSelectionArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            uiText(lang, ar: 'إملاء', es: 'Dictado', other: 'Dictation'),
          ),
        ),
        body:
            sentence == null
                ? Center(
                  child: Text(
                    uiText(
                      lang,
                      ar: 'لا توجد جمل',
                      es: 'Sin frases',
                      other: 'No sentences',
                    ),
                  ),
                )
                : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      '${_index + 1}/${_order.length} · ✓ $_correct · ✗ $_wrong',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _play,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(
                        uiText(
                          lang,
                          ar: 'استمع',
                          es: 'Escuchar',
                          other: 'Listen',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _controller,
                      enabled: !_checked,
                      decoration: InputDecoration(
                        labelText: uiText(
                          lang,
                          ar: 'اكتب ما سمعته',
                          es: 'Escribe lo que escuchaste',
                          other: 'Type what you heard',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _check(),
                    ),
                    const SizedBox(height: 12),
                    if (!_checked)
                      Row(
                        children: [
                          FilledButton(
                            onPressed: () => _check(),
                            child: Text(
                              uiText(
                                lang,
                                ar: 'تحقق',
                                es: 'Comprobar',
                                other: 'Check',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => _check(reveal: true),
                            child: Text(
                              uiText(
                                lang,
                                ar: 'أظهر الإجابة',
                                es: 'Mostrar respuesta',
                                other: 'Show answer',
                              ),
                            ),
                          ),
                        ],
                      )
                    else ...[
                      Text(
                        _revealed
                            ? uiText(
                              lang,
                              ar: 'هذه هي الإجابة',
                              es: 'Esta es la respuesta',
                              other: 'This is the answer',
                            )
                            : _wasCorrect
                            ? uiText(
                              lang,
                              ar: 'صحيح!',
                              es: '¡Correcto!',
                              other: 'Correct!',
                            )
                            : uiText(
                              lang,
                              ar: 'ليس كذلك. حاول مرة أخرى لاحقاً.',
                              es: 'No es eso.',
                              other: 'Not quite.',
                            ),
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(
                          color:
                              _wasCorrect
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        sentence.es,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        sentence.en,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Text(
                        sentence.ar,
                        textDirection: TextDirection.rtl,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _next,
                        child: Text(
                          _index + 1 >= _order.length
                              ? uiText(
                                lang,
                                ar: 'انتهاء',
                                es: 'Terminar',
                                other: 'Finish',
                              )
                              : uiText(
                                lang,
                                ar: 'الجملة التالية',
                                es: 'Siguiente frase',
                                other: 'Next sentence',
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
      ),
    );
  }
}
