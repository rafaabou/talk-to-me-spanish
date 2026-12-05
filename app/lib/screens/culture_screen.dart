import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/culture_note.dart';
import '../services/app_state.dart';
import '../services/culture_repository.dart';
import '../services/ui_text.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/audio_button.dart';
import '../widgets/credit_footer.dart';

/// Social intelligence and culture (module 5): short notes that explain the
/// unwritten rules a visitor hits in the first weeks.
class CultureScreen extends StatefulWidget {
  const CultureScreen({super.key});

  @override
  State<CultureScreen> createState() => _CultureScreenState();
}

class _CultureScreenState extends State<CultureScreen> {
  CultureKit? _kit;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final kit = await CultureRepository.instance.load();
    if (!mounted) return;
    setState(() => _kit = kit);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final kit = _kit;
    return AppSelectionArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            uiText(
              lang,
              ar: 'الثقافة والتعامل',
              es: 'Cultura y convivencia',
              other: 'Culture & etiquette',
            ),
          ),
        ),
        body:
            kit == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final option in ['all', 'social', 'culture'])
                          ChoiceChip(
                            label: Text(
                              option == 'all'
                                  ? uiText(
                                    lang,
                                    ar: 'الكل',
                                    es: 'Todo',
                                    other: 'All',
                                  )
                                  : option == 'social'
                                  ? uiText(
                                    lang,
                                    ar: 'اجتماعي',
                                    es: 'Social',
                                    other: 'Social',
                                  )
                                  : uiText(
                                    lang,
                                    ar: 'ثقافة',
                                    es: 'Cultura',
                                    other: 'Culture',
                                  ),
                            ),
                            selected: _filter == option,
                            onSelected: (_) => setState(() => _filter = option),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final note in kit.notes.where(
                      (n) => _filter == 'all' || n.category == _filter,
                    ))
                      _NoteCard(note: note, lang: lang),
                    const CreditFooter(),
                  ],
                ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final CultureNote note;
  final String lang;
  const _NoteCard({required this.note, required this.lang});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    note.title.tr(lang),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (note.phrase.isNotEmpty)
                  AudioButton(
                    text: note.phrase,
                    lang: 'es',
                    uiLang: lang,
                    compact: true,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(note.body.tr(lang)),
            if (note.phrase.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '"${note.phrase}"',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
