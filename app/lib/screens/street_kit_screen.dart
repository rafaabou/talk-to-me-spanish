import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/street_kit.dart';
import '../services/app_state.dart';
import '../services/playlist_audio_controller.dart';
import '../services/street_cards_service.dart';
import '../services/street_kit_repository.dart';
import '../services/ui_text.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/credit_footer.dart';
import '../widgets/tri_block.dart';
import '../widgets/vlc_player_bar.dart';

/// Offline street/survival decks (features 2, 3, 5, 6, 7, 41, 46, 47).
///
/// One screen serves every deck from [StreetKitRepository], including the
/// red, large-text emergency tab.
class StreetKitScreen extends StatefulWidget {
  final String? initialCategoryId;

  const StreetKitScreen({super.key, this.initialCategoryId});

  @override
  State<StreetKitScreen> createState() => _StreetKitScreenState();
}

class _StreetKitScreenState extends State<StreetKitScreen>
    with SingleTickerProviderStateMixin {
  StreetKit? _kit;
  TabController? _tabs;
  String? _loadedDeckId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final kit = await StreetKitRepository.instance.load();
    if (!mounted) return;
    if (kit.categories.isNotEmpty) {
      final found = kit.categories.indexWhere(
        (c) => c.id == widget.initialCategoryId,
      );
      final start = found < 0 ? 0 : found;
      _tabs = TabController(
        length: kit.categories.length,
        vsync: this,
        initialIndex: start,
      )..addListener(_onTabChanged);
      unawaited(
        _loadDeck(
          kit.categories[start].items,
          0,
          deckId: kit.categories[start].id,
        ),
      );
    }
    setState(() => _kit = kit);
  }

  Future<void> _loadDeck(
    List<StreetItem> items,
    int index, {
    String? deckId,
    bool autoplay = false,
  }) async {
    _loadedDeckId = deckId;
    await PlaylistAudioController.instance.load(
      [for (final item in items) PlaylistTrack.es(item.text.es)],
      index: index,
      autoplay: autoplay,
    );
  }

  void _onTabChanged() {
    final tabs = _tabs;
    final kit = _kit;
    if (tabs == null || kit == null || tabs.indexIsChanging) return;
    final category = kit.categories[tabs.index];
    if (_loadedDeckId == category.id) return;
    if (PlaylistAudioController.instance.isPlaying) return;
    unawaited(_loadDeck(category.items, 0, deckId: category.id));
  }

  void _playItem(StreetCategory category, int index) {
    unawaited(
      _loadDeck(category.items, index, deckId: category.id, autoplay: true),
    );
  }

  @override
  void dispose() {
    _tabs?.removeListener(_onTabChanged);
    _tabs?.dispose();
    unawaited(PlaylistAudioController.instance.stop());
    super.dispose();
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
            uiText(lang, ar: 'شارع', es: 'En la calle', other: 'Street kit'),
          ),
        ),
        body:
            kit == null
                ? const Center(child: CircularProgressIndicator())
                : _buildTabs(kit, lang),
        bottomNavigationBar:
            kit == null
                ? null
                : VlcPlayerBar(
                  controller: PlaylistAudioController.instance,
                  lang: lang,
                ),
      ),
    );
  }

  Widget _buildTabs(StreetKit kit, String lang) {
    final categories = kit.categories;
    final tabs = _tabs;
    if (tabs == null) return const SizedBox.shrink();
    return Column(
      children: [
        TabBar(
          controller: tabs,
          isScrollable: true,
          tabs: [
            for (final c in categories)
              Tab(text: '${c.emoji} ${c.title.tr(lang)}'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: tabs,
            children: [for (final c in categories) _buildCategory(c, lang)],
          ),
        ),
      ],
    );
  }

  Widget _buildCategory(StreetCategory category, String lang) {
    if (category.items.isEmpty) {
      return const Center(child: Text('—'));
    }
    if (category.emergency) {
      return ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (var i = 0; i < category.items.length; i++)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TriBlock(
                  category.items[i].text,
                  audio: true,
                  large: true,
                  color: Theme.of(context).colorScheme.onErrorContainer,
                  onPlay: () => _playItem(category, i),
                ),
              ),
            ),
          const CreditFooter(),
        ],
      );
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
                  child: TriBlock(
                    item.text,
                    compact: true,
                    audio: true,
                    onPlay: () => _playItem(category, i),
                  ),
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
