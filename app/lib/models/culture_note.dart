import 'course_models.dart';

/// One short, human-written note about Brazilian social behaviour or culture.
class CultureNote {
  final String category;
  final TriText title;
  final TriText body;
  final String phrase;

  const CultureNote({
    required this.category,
    required this.title,
    required this.body,
    this.phrase = '',
  });

  factory CultureNote.fromJson(Map<String, dynamic> json) {
    final rawPhrase = json['phrase'];
    final phrase =
        rawPhrase is String
            ? rawPhrase
            : rawPhrase is Map
            ? (rawPhrase['es'] as String? ?? '')
            : '';
    return CultureNote(
      category: json['category'] as String? ?? 'culture',
      title: TriText.fromJson(
        (json['title'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      body: TriText.fromJson(
        (json['body'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      phrase: phrase,
    );
  }

  bool get usable => title.es.trim().isNotEmpty && body.es.trim().isNotEmpty;
}

class CultureKit {
  final List<CultureNote> notes;
  const CultureKit(this.notes);

  factory CultureKit.fromJson(Map<String, dynamic> json) => CultureKit(
    (json['notes'] as List? ?? const [])
        .map((e) => CultureNote.fromJson((e as Map).cast<String, dynamic>()))
        .where((n) => n.usable)
        .toList(),
  );
}
