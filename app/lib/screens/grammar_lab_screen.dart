import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/grammar_lab.dart';
import '../services/app_state.dart';
import '../services/content_index.dart';
import '../services/gender_drill_service.dart';
import '../services/speech_drill_repository.dart';
import '../services/street_cards_service.dart';
import '../services/ui_text.dart';
import '../services/weak_spot_service.dart';
import '../services/word_order_service.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/audio_button.dart';
import '../widgets/credit_footer.dart';

/// Grammar lab (module 4): noun-gender drills derived from the course
/// vocabulary plus a curated false-friends deck.
class GrammarLabScreen extends StatefulWidget {
  const GrammarLabScreen({super.key});

  @override
  State<GrammarLabScreen> createState() => _GrammarLabScreenState();
}

class _GrammarLabScreenState extends State<GrammarLabScreen> {
  ContentIndex? _index;
  FalseFriendKit? _friends;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final index = await ContentIndexRepository.instance.load();
    final friends = await SpeechDrillRepository.instance.loadFalseFriends();
    if (!mounted) return;
    setState(() {
      _index = index;
      _friends = friends;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final index = _index;
    final friends = _friends;
    return AppSelectionArea(
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              uiText(
                lang,
                ar: 'مختبر القواعد',
                es: 'Laboratorio de gramática',
                other: 'Grammar lab',
              ),
            ),
            bottom: TabBar(
              tabs: [
                Tab(
                  text: uiText(
                    lang,
                    ar: 'الجنس',
                    es: 'Género',
                    other: 'Gender',
                  ),
                ),
                Tab(
                  text: uiText(
                    lang,
                    ar: 'أصدقاء كاذبون',
                    es: 'Falsos amigos',
                    other: 'False friends',
                  ),
                ),
                Tab(
                  text: uiText(
                    lang,
                    ar: 'ترتيب الكلمات',
                    es: 'Orden',
                    other: 'Word order',
                  ),
                ),
              ],
            ),
          ),
          body:
              index == null || friends == null
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                    children: [
                      _GenderTab(
                        key: ValueKey(lang),
                        vocab: index.vocab,
                        lang: lang,
                      ),
                      _FalseFriendsTab(friends: friends.friends, lang: lang),
                      _WordForgeTab(
                        key: ValueKey('forge-$lang'),
                        vocab: index.vocab,
                        dialogue: index.dialogue,
                        lang: lang,
                      ),
                    ],
                  ),
        ),
      ),
    );
  }
}

class _GenderTab extends StatefulWidget {
  final List<IndexVocab> vocab;
  final String lang;
  const _GenderTab({super.key, required this.vocab, required this.lang});

  @override
  State<_GenderTab> createState() => _GenderTabState();
}

class _GenderTabState extends State<_GenderTab> {
  late List<GenderPrompt> _prompts;
  int _index = 0;
  String? _picked;
  int _correct = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _prompts = buildGenderPrompts(widget.vocab, lang: widget.lang);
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
    if (!isCorrect) {
      await WeakSpotService.instance.record('gender');
    }
  }

  void _next() {
    if (_index + 1 >= _prompts.length) return;
    setState(() {
      _index++;
      _picked = null;
    });
  }

  String _label(String key) => uiText(
    widget.lang,
    ar: key == 'feminine' ? 'مؤنث' : 'مذكر',
    es: key == 'feminine' ? 'Femenino' : 'Masculino',
    other: key == 'feminine' ? 'Feminine' : 'Masculine',
  );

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
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  prompt.es,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (prompt.meaning.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    prompt.meaning,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final key in ['masculine', 'feminine'])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: () => _pick(key),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor:
                    _picked == null
                        ? null
                        : key == prompt.answer
                        ? Colors.green.withValues(alpha: 0.15)
                        : key == _picked
                        ? scheme.errorContainer
                        : null,
                side:
                    _picked != null && key == prompt.answer
                        ? const BorderSide(color: Colors.green)
                        : null,
              ),
              child: Text(_label(key)),
            ),
          ),
        if (_picked != null) ...[
          const SizedBox(height: 8),
          Text(
            _picked == prompt.answer
                ? uiText(lang, ar: 'صحيح!', es: '¡Eso!', other: 'Correct!')
                : '${uiText(lang, ar: 'الصحيح:', es: 'Respuesta:', other: 'Answer:')} ${_label(prompt.answer)}',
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

class _FalseFriendsTab extends StatelessWidget {
  final List<FalseFriend> friends;
  final String lang;
  const _FalseFriendsTab({required this.friends, required this.lang});

  Future<void> _save(BuildContext context, FalseFriend f) async {
    await StreetCardsService.instance.add(
      es: f.es,
      note: 'False friend: ${f.means.en}',
      source: 'false_friend',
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
      itemCount: friends.length + 1,
      itemBuilder: (context, i) {
        if (i == friends.length) return const CreditFooter();
        final f = friends[i];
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
                        f.es,
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '✗ ${f.looksLike}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '✓ ${f.means.tr(lang)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        f.note.tr(lang),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                AudioButton(
                  text: f.es,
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
                  onPressed: () => _save(context, f),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WordForgeTab extends StatefulWidget {
  final List<IndexVocab> vocab;
  final List<IndexDialogue> dialogue;
  final String lang;
  const _WordForgeTab({
    super.key,
    required this.vocab,
    required this.dialogue,
    required this.lang,
  });

  @override
  State<_WordForgeTab> createState() => _WordForgeTabState();
}

class _WordForgeTabState extends State<_WordForgeTab> {
  late List<WordOrderPrompt> _prompts;
  int _index = 0;
  List<String> _remaining = const [];
  List<String> _picked = const [];
  bool? _correct;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _prompts = buildWordOrderPrompts(
      widget.vocab,
      widget.dialogue,
      lang: widget.lang,
    );
    _index = 0;
    _loadPrompt();
  }

  void _loadPrompt() {
    _remaining = _prompts.isEmpty ? [] : [..._prompts[_index].words];
    _picked = [];
    _correct = null;
  }

  void _restart() => setState(_start);

  void _take(int i) {
    if (_correct != null) return;
    setState(() {
      _picked.add(_remaining.removeAt(i));
      _correct = null;
    });
  }

  void _undo() {
    if (_correct != null || _picked.isEmpty) return;
    setState(() {
      _remaining.add(_picked.removeLast());
    });
  }

  Future<void> _check() async {
    if (_prompts.isEmpty) return;
    final prompt = _prompts[_index];
    final ok = _picked.join(' ') == prompt.sentence;
    setState(() => _correct = ok);
    if (!ok) await WeakSpotService.instance.record('word_order');
  }

  void _next() {
    if (_index + 1 >= _prompts.length) return;
    setState(() {
      _index++;
      _loadPrompt();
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
    final done = _index + 1 >= _prompts.length && _correct == true;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${_index + 1}/${_prompts.length}',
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
        if (prompt.meaning.isNotEmpty)
          Text(prompt.meaning, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  _correct == null
                      ? scheme.outlineVariant
                      : _correct!
                      ? Colors.green
                      : scheme.error,
            ),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final word in _picked)
                ActionChip(label: Text(word), onPressed: _undo),
              if (_picked.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    uiText(
                      lang,
                      ar: 'اضغط الكلمات بالترتيب',
                      es: 'Toca las palabras en orden',
                      other: 'Tap the words in order',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < _remaining.length; i++)
              ActionChip(label: Text(_remaining[i]), onPressed: () => _take(i)),
          ],
        ),
        const SizedBox(height: 16),
        if (_correct == null)
          FilledButton.icon(
            onPressed: _picked.length == prompt.words.length ? _check : null,
            icon: const Icon(Icons.check),
            label: Text(
              uiText(lang, ar: 'تحقق', es: 'Comprobar', other: 'Check'),
            ),
          )
        else ...[
          Text(
            _correct!
                ? uiText(lang, ar: 'صحيح!', es: '¡Perfecto!', other: 'Perfect!')
                : '${uiText(lang, ar: 'الصحيح:', es: 'Orden:', other: 'Correct:')} ${prompt.sentence}',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: _correct! ? Colors.green : scheme.error,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (_correct! && !done)
            FilledButton.icon(
              onPressed: _next,
              icon: const Icon(Icons.arrow_forward),
              label: Text(
                uiText(lang, ar: 'التالي', es: 'Siguiente', other: 'Next'),
              ),
            )
          else
            FilledButton.icon(
              onPressed: _correct! ? _restart : () => setState(_loadPrompt),
              icon: Icon(_correct! ? Icons.replay : Icons.refresh),
              label: Text(
                _correct!
                    ? uiText(
                      lang,
                      ar: 'جلسة جديدة',
                      es: 'Nueva sesión',
                      other: 'New session',
                    )
                    : uiText(
                      lang,
                      ar: 'حاول مرة أخرى',
                      es: 'Intentar de nuevo',
                      other: 'Try again',
                    ),
              ),
            ),
        ],
        const CreditFooter(),
      ],
    );
  }
}
