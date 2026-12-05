import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../services/content_index.dart';
import '../services/listening_drill_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/ui_text.dart';
import '../services/weak_spot_service.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/credit_footer.dart';

/// Recall sprint (module 6): as many meaning matches as possible in 60 seconds.
///
/// Uses the same offline prompt builder as ear training, without audio, so the
/// exercise is pure recognition speed. The best score is stored locally.
class SpeedRoundScreen extends StatefulWidget {
  const SpeedRoundScreen({super.key});

  @override
  State<SpeedRoundScreen> createState() => _SpeedRoundScreenState();
}

class _SpeedRoundScreenState extends State<SpeedRoundScreen> {
  static const int _roundSeconds = 60;

  ContentIndex? _index;
  List<ListeningPrompt> _prompts = const [];
  int _indexAt = 0;
  int _correct = 0;
  int _best = 0;
  int _secondsLeft = _roundSeconds;
  Timer? _timer;
  bool _running = false;
  bool _finished = false;
  String? _picked;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static const String _bestKey = 'speed_round_best';

  Future<void> _load() async {
    final index = await ContentIndexRepository.instance.load();
    final prefs = await SharedPreferences.getInstance();
    final best = prefs.getInt(_bestKey) ?? 0;
    if (!mounted) return;
    setState(() {
      _index = index;
      _best = best;
    });
  }

  void _start() {
    final index = _index;
    if (index == null) return;
    final lang = context.read<AppState>().lang;
    _timer?.cancel();
    final prompts = buildListeningPrompts(
      index.vocab,
      lang: lang,
      count: 80,
      optionCount: 4,
    );
    if (prompts.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              uiText(
                lang,
                ar: 'لا توجد بيانات كافية',
                es: 'Sin datos suficientes',
                other: 'Not enough data',
              ),
            ),
          ),
        );
      return;
    }
    setState(() {
      _prompts = prompts;
      _indexAt = 0;
      _correct = 0;
      _secondsLeft = _roundSeconds;
      _running = true;
      _finished = false;
      _picked = null;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) _finish();
    });
  }

  Future<void> _finish() async {
    _timer?.cancel();
    if (!mounted) return;
    setState(() {
      _running = false;
      _finished = true;
    });
    final prefs = await SharedPreferences.getInstance();
    final prev = prefs.getInt(_bestKey) ?? 0;
    final best = _correct > prev ? _correct : prev;
    if (_correct > prev) await prefs.setInt(_bestKey, _correct);
    if (!mounted) return;
    setState(() => _best = best);
  }

  Future<void> _pick(String option) async {
    if (_picked != null || !_running) return;
    final prompt = _prompts[_indexAt];
    final correct = option == prompt.answer;
    setState(() {
      _picked = option;
      if (correct) _correct++;
    });
    if (!correct) await WeakSpotService.instance.record('vocabulary');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted || !_running) return;
    if (_indexAt + 1 >= _prompts.length) {
      await _finish();
      return;
    }
    setState(() {
      _indexAt++;
      _picked = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final index = _index;
    return AppSelectionArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            uiText(
              lang,
              ar: 'سباق الاسترجاع',
              es: 'Sprint de memoria',
              other: 'Recall sprint',
            ),
          ),
          actions: [
            if (_running)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    '$_secondsLeft s',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color:
                          _secondsLeft <= 10
                              ? Theme.of(context).colorScheme.error
                              : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        body:
            index == null
                ? const Center(child: CircularProgressIndicator())
                : _finished
                ? _Results(
                  correct: _correct,
                  best: _best,
                  lang: lang,
                  onAgain: _start,
                )
                : _running
                ? _Drill(
                  prompt: _prompts[_indexAt],
                  position: _indexAt + 1,
                  total: _prompts.length,
                  correct: _correct,
                  picked: _picked,
                  lang: lang,
                  onPick: _pick,
                )
                : _Intro(best: _best, lang: lang, onStart: _start),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  final int best;
  final String lang;
  final VoidCallback onStart;
  const _Intro({required this.best, required this.lang, required this.onStart});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        Icon(
          Icons.bolt,
          size: 72,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          uiText(
            lang,
            ar: '60 ثانية لأكبر عدد من الكلمات',
            es: '60 segundos para acertar el máximo de palabras',
            other: 'Match as many words as you can in 60 seconds',
          ),
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          uiText(
            lang,
            ar: 'اقرأ الكلمة البرتغالية واختر المعنى بسرعة.',
            es: 'Lee la palabra en español y elige el significado.',
            other: 'Read the Portuguese word and pick the meaning fast.',
          ),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Text(
          '${uiText(lang, ar: 'أفضل نتيجة', es: 'Mejor resultado', other: 'Best')}: $best',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onStart,
          icon: const Icon(Icons.play_arrow),
          label: Text(uiText(lang, ar: 'ابدأ', es: 'Empezar', other: 'Start')),
        ),
        const SizedBox(height: 12),
        const CreditFooter(),
      ],
    );
  }
}

class _Drill extends StatelessWidget {
  final ListeningPrompt prompt;
  final int position;
  final int total;
  final int correct;
  final String? picked;
  final String lang;
  final ValueChanged<String> onPick;

  const _Drill({
    required this.prompt,
    required this.position,
    required this.total,
    required this.correct,
    required this.picked,
    required this.lang,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '$position · ${uiText(lang, ar: 'صحيح', es: 'Aciertos', other: 'Correct')}: $correct',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              prompt.es,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final option in prompt.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: () => onPick(option),
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                backgroundColor:
                    picked == null
                        ? null
                        : option == prompt.answer
                        ? Colors.green.withValues(alpha: 0.15)
                        : option == picked
                        ? scheme.errorContainer
                        : null,
              ),
              child: Text(option),
            ),
          ),
      ],
    );
  }
}

class _Results extends StatelessWidget {
  final int correct;
  final int best;
  final String lang;
  final VoidCallback onAgain;
  const _Results({
    required this.correct,
    required this.best,
    required this.lang,
    required this.onAgain,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        Icon(
          correct > 0 ? Icons.emoji_events : Icons.timer_off,
          size: 72,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          '$correct',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          uiText(
            lang,
            ar: 'إجابات صحيحة',
            es: 'aciertos',
            other: 'correct answers',
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          '${uiText(lang, ar: 'أفضل نتيجة', es: 'Mejor resultado', other: 'Best')}: $best',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onAgain,
          icon: const Icon(Icons.replay),
          label: Text(
            uiText(
              lang,
              ar: 'مرة أخرى',
              es: 'Jugar de nuevo',
              other: 'Play again',
            ),
          ),
        ),
        const CreditFooter(),
      ],
    );
  }
}
