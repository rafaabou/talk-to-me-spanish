import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/app_state.dart';
import '../services/ui_text.dart';
import '../services/weak_spot_service.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/credit_footer.dart';
import 'flashcard_screen.dart';

/// Local mistake analytics (module 6): ranks the learner's recurring error
/// categories and jumps straight into a weakest-first review.
class WeakSpotsScreen extends StatefulWidget {
  const WeakSpotsScreen({super.key});

  @override
  State<WeakSpotsScreen> createState() => _WeakSpotsScreenState();
}

class _WeakSpotsScreenState extends State<WeakSpotsScreen> {
  List<MapEntry<String, int>> _top = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final top = await WeakSpotService.instance.top(limit: 8);
    if (!mounted) return;
    setState(() => _top = top);
  }

  Future<void> _reset() async {
    await WeakSpotService.instance.reset();
    if (!mounted) return;
    setState(() => _top = const []);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final max =
        _top.isEmpty
            ? 1
            : _top.map((e) => e.value).reduce((a, b) => a > b ? a : b);
    return AppSelectionArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            uiText(
              lang,
              ar: 'نقاط الضعف',
              es: 'Puntos débiles',
              other: 'Weak spots',
            ),
          ),
          actions: [
            IconButton(
              tooltip: uiText(
                lang,
                ar: 'إعادة تعيين',
                es: 'Reiniciar',
                other: 'Reset',
              ),
              icon: const Icon(Icons.restart_alt),
              onPressed: _top.isEmpty ? null : _reset,
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_top.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    uiText(
                      lang,
                      ar:
                          'لا توجد أخطاء مسجلة بعد. راجع البطاقات وستظهر هنا الفئات التي تحتاج تدريباً.',
                      es:
                          'Aún no hay errores registrados. Repasa las tarjetas y aquí aparecerán las categorías que necesitan práctica.',
                      other:
                          'No mistakes recorded yet. Review cards and the categories that need practice will show up here.',
                    ),
                  ),
                ),
              )
            else
              for (final entry in _top)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                WeakSpotService.labels[entry.key] ?? entry.key,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                            Text('${entry.value}'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: entry.value / max,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const FlashcardScreen(weakestFirst: true),
                    ),
                  ),
              icon: const Icon(Icons.fitness_center),
              label: Text(
                uiText(
                  lang,
                  ar: 'ابدأ مراجعة مركّزة',
                  es: 'Empezar repaso enfocado',
                  other: 'Start a focused review',
                ),
              ),
            ),
            const CreditFooter(),
          ],
        ),
      ),
    );
  }
}
