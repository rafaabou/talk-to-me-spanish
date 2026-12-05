import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Local error analytics (features 30/60): counts recurring mistake categories
/// so the app can suggest a targeted three-minute drill. Stored as one JSON
/// map in SharedPreferences; no network, no identifiers.
class WeakSpotService {
  static final WeakSpotService instance = WeakSpotService._();
  WeakSpotService._();

  static const String _key = 'weak_spot_counts';

  /// Stable category ids. Keep these in sync with [labels].
  static const List<String> categories = [
    'ser_estar',
    'gender',
    'preposition',
    'verb_tense',
    'vocabulary',
    'pronunciation',
    'word_order',
    'listening',
  ];

  static const Map<String, String> labels = {
    'ser_estar': 'Ser vs Estar',
    'gender': 'Noun gender (o/a)',
    'preposition': 'Preposition contractions',
    'verb_tense': 'Verb tense',
    'vocabulary': 'Vocabulary recall',
    'pronunciation': 'Pronunciation',
    'word_order': 'Word order',
    'listening': 'Listening',
  };

  Future<Map<String, int>> counts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  Future<void> record(String category, {int weight = 1}) async {
    if (!categories.contains(category) || weight <= 0) return;
    final current = await counts();
    current[category] = (current[category] ?? 0) + weight;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(current));
  }

  /// Highest-count categories first, ties broken by [categories] order.
  Future<List<MapEntry<String, int>>> top({int limit = 3}) async {
    final current = await counts();
    final entries =
        current.entries.where((e) => e.value > 0).toList()..sort((a, b) {
          final byCount = b.value.compareTo(a.value);
          if (byCount != 0) return byCount;
          return categories.indexOf(a.key).compareTo(categories.indexOf(b.key));
        });
    return entries.take(limit).toList();
  }

  Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
