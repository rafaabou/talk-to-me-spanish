import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/course_models.dart';
import 'progress_service.dart';

/// A user-captured phrase (feature 1: Quick Street Capture).
///
/// Stored locally as JSON in SharedPreferences and keyed by `custom:<ms>` so it
/// can live in the same FSRS queue as course vocabulary.
class StreetCard {
  final String id;
  final String es;
  final String en;
  final String ar;
  final String note;
  final String source;
  final DateTime createdAt;

  const StreetCard({
    required this.id,
    required this.es,
    required this.en,
    required this.ar,
    required this.note,
    required this.source,
    required this.createdAt,
  });

  TriText get text => TriText(es, en, ar);

  Map<String, dynamic> toJson() => {
    'id': id,
    'es': es,
    'en': en,
    'ar': ar,
    'note': note,
    'source': source,
    'createdAt': createdAt.toIso8601String(),
  };

  factory StreetCard.fromJson(Map<String, dynamic> json) => StreetCard(
    id: json['id'] as String? ?? '',
    es: json['es'] as String? ?? '',
    en: json['en'] as String? ?? '',
    ar: json['ar'] as String? ?? '',
    note: json['note'] as String? ?? '',
    source: json['source'] as String? ?? 'manual',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

class StreetCardsService {
  static final StreetCardsService instance = StreetCardsService._();
  StreetCardsService._();

  static const String _key = 'street_cards';
  static const String idPrefix = 'custom:';

  Future<List<StreetCard>> all() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const [];
    final cards = <StreetCard>[];
    for (final entry in raw) {
      try {
        cards.add(
          StreetCard.fromJson(jsonDecode(entry) as Map<String, dynamic>),
        );
      } catch (_) {
        // A single corrupt entry must not hide the rest of the user's cards.
      }
    }
    return cards;
  }

  Future<StreetCard?> get(String id) async {
    for (final card in await all()) {
      if (card.id == id) return card;
    }
    return null;
  }

  /// Captures a phrase and puts it in the FSRS queue immediately as a
  /// high-priority card (due now).
  Future<StreetCard> add({
    required String es,
    String en = '',
    String ar = '',
    String note = '',
    String source = 'manual',
  }) async {
    final cards = await all();
    var id = '$idPrefix${DateTime.now().millisecondsSinceEpoch}';
    // Two taps inside the same millisecond must not overwrite each other.
    var suffix = 1;
    while (cards.any((c) => c.id == id)) {
      id = '$idPrefix${DateTime.now().millisecondsSinceEpoch}-${suffix++}';
    }
    final card = StreetCard(
      id: id,
      es: es.trim(),
      en: en.trim(),
      ar: ar.trim(),
      note: note.trim(),
      source: source,
      createdAt: DateTime.now(),
    );
    cards.add(card);
    await _save(cards);
    await ProgressService.instance.addCustomCardToReview(card.id);
    return card;
  }

  Future<void> remove(String id) async {
    final cards = await all();
    cards.removeWhere((c) => c.id == id);
    await _save(cards);
  }

  Future<void> _save(List<StreetCard> cards) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _key,
      cards.map((c) => jsonEncode(c.toJson())).toList(),
    );
  }
}
