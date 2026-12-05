import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/speech_drills.dart';
import '../services/app_state.dart';
import '../services/content_index.dart';
import '../services/listening_drill_service.dart';
import '../services/progress_service.dart';
import '../services/speech_drill_repository.dart';
import '../services/street_cards_service.dart';
import '../services/ui_text.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/audio_button.dart';
import '../widgets/credit_footer.dart';

/// Connected speech + ear training (module 2).
///
/// Two offline drills: curated formal → casual reductions, and meaning
/// matching using the bundled lesson audio. No network, no synthesis.
class ListeningLabScreen extends StatefulWidget {
  const ListeningLabScreen({super.key});

  @override
  State<ListeningLabScreen> createState() => _ListeningLabScreenState();
}

class _ListeningLabScreenState extends State<ListeningLabScreen> {
  ReductionKit? _kit;
  ContentIndex? _index;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final kit = await SpeechDrillRepository.instance.load();
    final index = await ContentIndexRepository.instance.load();
    if (!mounted) return;
    setState(() {
      _kit = kit;
      _index = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final kit = _kit;
    final index = _index;
    return AppSelectionArea(
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              uiText(
                lang,
                ar: 'مختبر الاستماع',
                es: 'Laboratorio de escucha',
                other: 'Listening lab',
              ),
            ),
            bottom: TabBar(
              tabs: [
                Tab(
                  text: uiText(
                    lang,
                    ar: 'الكلام المتصل',
                    es: 'Habla conectada',
                    other: 'Connected speech',
                  ),
                ),
                Tab(
                  text: uiText(
                    lang,
                    ar: 'تدريب الأذن',
                    es: 'Entrenamiento de oído',
                    other: 'Ear training',
                  ),
                ),
              ],
            ),
          ),
          body:
              kit == null || index == null
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                    children: [
                      _ReductionsTab(kit: kit, lang: lang),
                      _EarTrainingTab(
                        key: ValueKey(lang),
                        vocab: index.vocab,
                        lang: lang,
                      ),
                    ],
                  ),
        ),
      ),
    );
  }
}

class _ReductionsTab extends StatelessWidget {
  final ReductionKit kit;
  final String lang;
  const _ReductionsTab({required this.kit, required this.lang});

  Future<void> _save(BuildContext context, Reduction r) async {
    await StreetCardsService.instance.add(
      es: r.casual,
      note: 'Formal: ${r.formal}',
      source: 'connected_speech',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            uiText(
              lang,
              ar: 'أُضيفت إلى البطاقات',
              es: 'Añadido a tus tarjetas',
              other: 'Added to your cards',
            ),
          ),
          duration: const Duration(seconds: 1),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: kit.reductions.length + 1,
      itemBuilder: (context, i) {
        if (i == kit.reductions.length) return const CreditFooter();
        final r = kit.reductions[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.formal,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.arrow_forward,
                            size: 16,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              r.casual,
                              style: Theme.of(
                                context,
                              ).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: scheme.primary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        r.explanation.tr(lang),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                AudioButton(
                  text: r.formal,
                  lang: 'es',
                  uiLang: lang,
                  compact: true,
                ),
                IconButton(
                  tooltip: uiText(
                    lang,
                    ar: 'حفظ',
                    es: 'Guardar',
                    other: 'Save card',
                  ),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  onPressed: () => _save(context, r),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EarTrainingTab extends StatefulWidget {
  final List<IndexVocab> vocab;
  final String lang;
  const _EarTrainingTab({super.key, required this.vocab, required this.lang});

  @override
  State<_EarTrainingTab> createState() => _EarTrainingTabState();
}

class _EarTrainingTabState extends State<_EarTrainingTab> {
  late List<ListeningPrompt> _prompts;
  int _index = 0;
  String? _picked;
  int _correct = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _prompts = buildListeningPrompts(widget.vocab, lang: widget.lang);
    _index = 0;
    _picked = null;
    _correct = 0;
  }

  void _restart() => setState(_start);

  Future<void> _pick(String option) async {
    if (_picked != null) return;
    final prompt = _prompts[_index];
    final isCorrect = option == prompt.answer;
    setState(() {
      _picked = option;
      if (isCorrect) _correct++;
    });
    if (isCorrect) {
      await ProgressService.instance.incrementListeningDrills(1);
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
    final lang = widget.lang;
    if (_prompts.isEmpty) {
      return Center(
        child: Text(
          uiText(
            lang,
            ar: 'لا توجد بيانات كافية',
            es: 'Sin datos suficientes',
            other: 'Not enough data',
          ),
        ),
      );
    }
    final prompt = _prompts[_index];
    final scheme = Theme.of(context).colorScheme;
    final done = _index + 1 >= _prompts.length && _picked != null;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${_index + 1}/${_prompts.length} · ${uiText(lang, ar: 'صحيح', es: 'Aciertos', other: 'Correct')}: $_correct',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            IconButton(
              tooltip: uiText(
                lang,
                ar: 'إعادة',
                es: 'Reiniciar',
                other: 'Restart',
              ),
              icon: const Icon(Icons.refresh),
              onPressed: _restart,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                AudioButton(text: prompt.es, lang: 'es', uiLang: lang),
                const SizedBox(height: 8),
                Text(
                  uiText(
                    lang,
                    ar: 'ماذا سمعت؟',
                    es: '¿Qué escuchaste?',
                    other: 'What did you hear?',
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (prompt.ipa.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    prompt.ipa,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final option in prompt.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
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
              onPressed: () => _pick(option),
              child: Text(option),
            ),
          ),
        if (_picked != null) ...[
          const SizedBox(height: 8),
          Text(
            _picked == prompt.answer
                ? uiText(lang, ar: 'صحيح!', es: '¡Eso!', other: 'Correct!')
                : '${uiText(lang, ar: 'الصحيح:', es: 'Respuesta:', other: 'Answer:')} ${prompt.answer}',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: _picked == prompt.answer ? Colors.green : scheme.error,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          if (!done)
            FilledButton.icon(
              onPressed: _next,
              icon: const Icon(Icons.arrow_forward),
              label: Text(
                uiText(lang, ar: 'التالي', es: 'Siguiente', other: 'Next'),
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
    );
  }
}
