import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/verb_models.dart';
import '../services/app_state.dart';
import '../services/conjugation_drill_service.dart';
import '../services/ui_text.dart';
import '../services/verb_repository.dart';
import '../services/weak_spot_service.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/credit_footer.dart';

/// Offline conjugation drill (module 7): generated on the device from the
/// bundled verb table, so the combinations never run out and nothing is sent
/// anywhere.
class ConjugationDrillScreen extends StatefulWidget {
  const ConjugationDrillScreen({super.key});

  @override
  State<ConjugationDrillScreen> createState() => _ConjugationDrillScreenState();
}

class _ConjugationDrillScreenState extends State<ConjugationDrillScreen> {
  VerbData? _data;
  List<ConjugationPrompt> _prompts = const [];
  int _index = 0;
  int _correct = 0;
  String? _picked;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await VerbRepository.instance.loadVerbs();
    if (!mounted) return;
    setState(() {
      _data = data;
      _prompts = _build();
    });
  }

  List<ConjugationPrompt> _build() {
    final data = _data;
    if (data == null) return const [];
    return buildConjugationPrompts(data, lang: context.read<AppState>().lang);
  }

  void _restart() => setState(() {
    _prompts = _build();
    _index = 0;
    _correct = 0;
    _picked = null;
  });

  Future<void> _pick(String option) async {
    if (_picked != null) return;
    final prompt = _prompts[_index];
    final isCorrect = option == prompt.answer;
    setState(() {
      _picked = option;
      if (isCorrect) _correct++;
    });
    if (!isCorrect) {
      await WeakSpotService.instance.record('verb_tense');
    }
  }

  void _next() {
    if (_index + 1 >= _prompts.length) return;
    setState(() {
      _index++;
      _picked = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final scheme = Theme.of(context).colorScheme;
    final prompt = _prompts.isEmpty ? null : _prompts[_index];
    final done = _index + 1 >= _prompts.length && _picked != null;
    return AppSelectionArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            uiText(
              lang,
              ar: 'تدريب التصريف',
              es: 'Práctica de conjugación',
              other: 'Conjugation drill',
            ),
          ),
          actions: [
            IconButton(
              tooltip: uiText(
                lang,
                ar: 'إعادة',
                es: 'Reiniciar',
                other: 'Restart',
              ),
              icon: const Icon(Icons.refresh),
              onPressed: _data == null ? null : _restart,
            ),
          ],
        ),
        body:
            _data == null
                ? const Center(child: CircularProgressIndicator())
                : prompt == null
                ? Center(
                  child: Text(
                    uiText(
                      lang,
                      ar: 'لا توجد بيانات كافية',
                      es: 'Sin datos suficientes',
                      other: 'Not enough data',
                    ),
                  ),
                )
                : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      '${_index + 1}/${_prompts.length} · ${uiText(lang, ar: 'صحيح', es: 'Aciertos', other: 'Correct')}: $_correct',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Text(
                              prompt.verb.inf,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              prompt.verb.en,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '${prompt.person} · ${prompt.tenseLabel}',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(color: scheme.primary),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final option in prompt.options)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          onPressed: () => _pick(option),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor:
                                _picked == null
                                    ? null
                                    : option == prompt.answer
                                    ? Colors.green.withValues(alpha: 0.15)
                                    : option == _picked
                                    ? scheme.errorContainer
                                    : null,
                            side:
                                _picked != null && option == prompt.answer
                                    ? const BorderSide(color: Colors.green)
                                    : null,
                          ),
                          child: Text(option),
                        ),
                      ),
                    if (_picked != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _picked == prompt.answer
                            ? uiText(
                              lang,
                              ar: 'صحيح!',
                              es: '¡Correcto!',
                              other: 'Correct!',
                            )
                            : '${uiText(lang, ar: 'الصحيح:', es: 'Respuesta:', other: 'Answer:')} ${prompt.answer}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color:
                              _picked == prompt.answer
                                  ? Colors.green
                                  : scheme.error,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (!done)
                        FilledButton.icon(
                          onPressed: _next,
                          icon: const Icon(Icons.arrow_forward),
                          label: Text(
                            uiText(
                              lang,
                              ar: 'التالي',
                              es: 'Siguiente',
                              other: 'Next',
                            ),
                          ),
                        )
                      else
                        FilledButton.icon(
                          onPressed: _restart,
                          icon: const Icon(Icons.replay),
                          label: Text(
                            uiText(
                              lang,
                              ar: 'جلسة جديدة',
                              es: 'Nueva sesión',
                              other: 'New session',
                            ),
                          ),
                        ),
                    ],
                    const CreditFooter(),
                  ],
                ),
      ),
    );
  }
}
