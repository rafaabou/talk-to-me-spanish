import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/course_models.dart';
import '../models/culture_note.dart';
import '../models/grammar_lab.dart';
import '../models/speech_drills.dart';
import '../models/verb_models.dart';
import '../services/app_state.dart';
import '../services/content_index.dart';
import '../services/culture_repository.dart';
import '../services/playlist_audio_controller.dart';
import '../services/speech_drill_repository.dart';
import '../services/street_cards_service.dart';
import '../services/ui_text.dart';
import '../services/verb_repository.dart';
import '../widgets/app_selection_area.dart';
import '../widgets/credit_footer.dart';
import '../widgets/tri_block.dart';
import '../widgets/vlc_player_bar.dart';

/// One card shown in a study-kit tab.
class _StudyCard {
  final TriText text;
  final String note;
  final String source;
  final String key;

  const _StudyCard({
    required this.text,
    this.note = '',
    this.source = 'study_kit',
    required this.key,
  });
}

class _StudyTab {
  final String id;
  final String emoji;
  final TriText title;
  final List<_StudyCard> cards;

  const _StudyTab({
    required this.id,
    required this.emoji,
    required this.title,
    required this.cards,
  });
}

/// Street-kit-style deck for flashcards, grammar, verbs, listening, speaking
/// and culture. Each tab is a playlist played by the VLC-style bar.
class StudyKitScreen extends StatefulWidget {
  final String? initialTabId;

  const StudyKitScreen({super.key, this.initialTabId});

  @override
  State<StudyKitScreen> createState() => _StudyKitScreenState();
}

class _StudyKitScreenState extends State<StudyKitScreen>
    with SingleTickerProviderStateMixin {
  List<_StudyTab>? _tabs;
  TabController? _tabController;
  String? _loadedTabId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait<Object>([
      ContentIndexRepository.instance.load(),
      VerbRepository.instance.loadVerbs(),
      CultureRepository.instance.load(),
      SpeechDrillRepository.instance.load(),
      SpeechDrillRepository.instance.loadFillers(),
      SpeechDrillRepository.instance.loadFalseFriends(),
    ]);
    if (!mounted) return;
    final index = results[0] as ContentIndex;
    final verbs = results[1] as VerbData;
    final culture = results[2] as CultureKit;
    final reductions = results[3] as ReductionKit;
    final fillers = results[4] as FillerKit;
    final falseFriends = results[5] as FalseFriendKit;

    final tabs = <_StudyTab>[
      _StudyTab(
        id: 'flashcards',
        emoji: '🃏',
        title: TriText('Tarjetas', 'Flashcards', 'بطاقات'),
        cards: [
          for (final v in index.vocab.take(300))
            _StudyCard(
              key: v.key,
              text: v.text,
              note: v.ipa,
              source: 'flashcard',
            ),
        ],
      ),
      _StudyTab(
        id: 'grammar',
        emoji: '📚',
        title: TriText('Gramática', 'Grammar', 'قواعد'),
        cards: [
          for (final g in index.grammar) ...[
            _StudyCard(
              key: 'grammar:${g.lesson}:${g.title.es}',
              text: g.title,
              note: g.lesson,
              source: 'grammar',
            ),
            for (final ex in g.examples.take(10))
              _StudyCard(
                key: 'grammar_ex:${g.lesson}:${ex.es}',
                text: ex,
                source: 'grammar',
              ),
          ],
          for (final ff in falseFriends.friends)
            _StudyCard(
              key: 'false_friend:${ff.es}',
              text: TriText(ff.es, ff.means.en, ff.means.ar),
              note: ff.looksLike,
              source: 'grammar',
            ),
        ],
      ),
      _StudyTab(
        id: 'verbs',
        emoji: '🔤',
        title: TriText('Verbos', 'Verbs', 'أفعال'),
        cards: [
          for (final v in verbs.verbs.take(300))
            _StudyCard(
              key: 'verb:${v.inf}',
              text: TriText(v.inf, v.en, v.ar),
              note: v.conjType,
              source: 'verb',
            ),
        ],
      ),
      _StudyTab(
        id: 'listening',
        emoji: '🎧',
        title: TriText('Escucha', 'Listening', 'استماع'),
        cards: [
          for (final r in reductions.reductions) ...[
            _StudyCard(
              key: 'reduction:${r.formal}',
              text: TriText(r.formal, r.explanation.en, r.explanation.ar),
              note: r.casual,
              source: 'listening',
            ),
            _StudyCard(
              key: 'reduction_casual:${r.casual}',
              text: TriText(r.casual, r.explanation.en, r.explanation.ar),
              note: r.formal,
              source: 'listening',
            ),
          ],
        ],
      ),
      _StudyTab(
        id: 'speaking',
        emoji: '🗣️',
        title: TriText('Habla', 'Speaking', 'تحدث'),
        cards: [
          for (final f in fillers.fillers)
            _StudyCard(
              key: 'filler:${f.es}',
              text: TriText(f.es, f.en, f.ar),
              note: f.note.es,
              source: 'speaking',
            ),
          for (final line in index.dialogue.take(120))
            _StudyCard(
              key: 'dialogue:${line.lesson}:${line.text.es}',
              text: line.text,
              note: line.lesson,
              source: 'speaking',
            ),
        ],
      ),
      _StudyTab(
        id: 'culture',
        emoji: '🌎',
        title: TriText('Cultura', 'Culture', 'ثقافة'),
        cards: [
          for (final n in culture.notes)
            _StudyCard(
              key: 'culture:${n.title.es}',
              text: TriText(
                n.phrase.isEmpty ? n.title.es : n.phrase,
                n.body.en,
                n.body.ar,
              ),
              note: n.title.es,
              source: 'culture',
            ),
        ],
      ),
    ];

    final found = tabs.indexWhere((t) => t.id == widget.initialTabId);
    final start = found < 0 ? 0 : found;
    _tabController = TabController(
      length: tabs.length,
      vsync: this,
      initialIndex: start,
    )..addListener(_onTabChanged);
    unawaited(_loadDeck(tabs[start], 0));
    setState(() => _tabs = tabs);
  }

  Future<void> _loadDeck(
    _StudyTab tab,
    int index, {
    bool autoplay = false,
  }) async {
    _loadedTabId = tab.id;
    await PlaylistAudioController.instance.load(
      [for (final card in tab.cards) PlaylistTrack.es(card.text.es)],
      index: index,
      autoplay: autoplay,
    );
  }

  void _onTabChanged() {
    final tabs = _tabs;
    final ctl = _tabController;
    if (tabs == null || ctl == null || ctl.indexIsChanging) return;
    final tab = tabs[ctl.index];
    if (_loadedTabId == tab.id) return;
    if (PlaylistAudioController.instance.isPlaying) return;
    unawaited(_loadDeck(tab, 0));
  }

  void _playCard(_StudyTab tab, int index) {
    unawaited(_loadDeck(tab, index, autoplay: true));
  }

  Future<void> _save(_StudyCard card) async {
    await StreetCardsService.instance.add(
      es: card.text.es,
      en: card.text.en,
      ar: card.text.ar,
      note: card.note,
      source: card.source,
    );
    if (!mounted) return;
    final lang = context.read<AppState>().lang;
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
  void dispose() {
    _tabController?.removeListener(_onTabChanged);
    _tabController?.dispose();
    unawaited(PlaylistAudioController.instance.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final tabs = _tabs;
    return AppSelectionArea(
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            uiText(
              lang,
              ar: 'حقيبة الدراسة',
              es: 'Kit de estudio',
              other: 'Study kit',
            ),
          ),
        ),
        body:
            tabs == null
                ? const Center(child: CircularProgressIndicator())
                : Column(
                  children: [
                    TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      tabs: [
                        for (final tab in tabs)
                          Tab(text: '${tab.emoji} ${tab.title.tr(lang)}'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          for (final tab in tabs) _buildTab(tab, lang),
                        ],
                      ),
                    ),
                  ],
                ),
        bottomNavigationBar:
            tabs == null
                ? null
                : VlcPlayerBar(
                  controller: PlaylistAudioController.instance,
                  lang: lang,
                ),
      ),
    );
  }

  Widget _buildTab(_StudyTab tab, String lang) {
    if (tab.cards.isEmpty) return const Center(child: Text('—'));
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: tab.cards.length + 1,
      itemBuilder: (context, i) {
        if (i == tab.cards.length) return const CreditFooter();
        final card = tab.cards[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TriBlock(
                    card.text,
                    compact: true,
                    audio: true,
                    onPlay: () => _playCard(tab, i),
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
                  onPressed: () => _save(card),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
