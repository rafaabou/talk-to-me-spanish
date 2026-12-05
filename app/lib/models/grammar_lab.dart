import 'course_models.dart';

/// A Portuguese word that traps speakers of another language because it looks
/// like a word with a different meaning.
class FalseFriend {
  final String es;
  final String looksLike;
  final TriText means;
  final TriText note;

  const FalseFriend({
    required this.es,
    required this.looksLike,
    required this.means,
    required this.note,
  });

  factory FalseFriend.fromJson(Map<String, dynamic> json) => FalseFriend(
    es: json['es'] as String? ?? '',
    looksLike: json['looksLike'] as String? ?? '',
    means: TriText.fromJson(
      (json['means'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    note: TriText.fromJson(
      (json['note'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
  );

  bool get usable => es.trim().isNotEmpty && means.es.trim().isNotEmpty;
}

class FalseFriendKit {
  final List<FalseFriend> friends;
  const FalseFriendKit(this.friends);

  factory FalseFriendKit.fromJson(Map<String, dynamic> json) => FalseFriendKit(
    (json['friends'] as List? ?? const [])
        .map((e) => FalseFriend.fromJson((e as Map).cast<String, dynamic>()))
        .where((f) => f.usable)
        .toList(),
  );
}
