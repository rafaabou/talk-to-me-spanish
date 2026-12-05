import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/street_kit.dart';
import '../services/app_state.dart';
import '../services/street_cards_service.dart';
import '../services/street_kit_repository.dart';
import '../services/ui_text.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/credit_footer.dart';
import '../widgets/tri_block.dart';

/// Offline street/survival decks (features 2, 3, 5, 6, 7, 41, 46, 47).
///
/// One screen serves every deck from [StreetKitRepository]; [emergencyOnly]
/// renders the red, large-text emergency card view.
class StreetKitScreen extends StatefulWidget {
  final String? initialCategoryId;
  final bool emergencyOnly;

  const StreetKitScreen({
    super.key,
    this.initialCategoryId,
    this.emergencyOnly = false,
  });

  @override
  State<StreetKitScreen> createState() => _StreetKitScreenState();
}

class _StreetKitScreenState extends State<StreetKitScreen> {
  StreetKit? _kit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final kit = await StreetKitRepository.instance.load();
    if (!mounted) return;
    setState(() => _kit = kit);
  }

  Future<void> _save(StreetItem item) async {
    await StreetCardsService.instance.add(
      es: item.text.es,
      en: item.text.en,
      ar: item.text.ar,
      note: item.note,
      source: 'street_kit',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            uiText(
              context.read<AppState>().lang,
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
    final lang = context.watch<AppState>().lang;
    final kit = _kit;
    return AppSelectionArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.emergencyOnly
                ? uiText(
                  lang,
                  ar: 'طوارئ',
                  es: 'Emergencia',
                  other: 'Emergency',
                )
                : uiText(
                  lang,
                  ar: 'شارع',
                  es: 'En la calle',
                  other: 'Street kit',
                ),
          ),
        ),
        body:
            kit == null
                ? const Center(child: CircularProgressIndicator())
                : widget.emergencyOnly
                ? _buildEmergency(kit, lang)
                : _buildTabs(kit, lang),
      ),
    );
  }

  Widget _buildEmergency(StreetKit kit, String lang) {
    final items = kit.emergencyItems;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final item in items)
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TriBlock(item.text, audio: true),
            ),
          ),
        const CreditFooter(),
      ],
    );
  }

  Widget _buildTabs(StreetKit kit, String lang) {
    final categories = kit.categories;
    final initialIndex = categories.indexWhere(
      (c) => c.id == widget.initialCategoryId,
    );
    return DefaultTabController(
      length: categories.length,
      initialIndex: initialIndex < 0 ? 0 : initialIndex,
      child: Column(
        children: [
          TabBar(
            isScrollable: true,
            tabs: [
              for (final c in categories)
                Tab(text: '${c.emoji} ${c.title.tr(lang)}'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [for (final c in categories) _buildCategory(c, lang)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategory(StreetCategory category, String lang) {
    if (category.items.isEmpty) {
      return const Center(child: Text('—'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: category.items.length,
      itemBuilder: (context, i) {
        final item = category.items[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TriBlock(item.text, compact: true, audio: true),
                ),
                IconButton(
                  tooltip: uiText(
                    lang,
                    ar: 'حفظ',
                    es: 'Guardar',
                    other: 'Save card',
                  ),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  onPressed: () => _save(item),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
