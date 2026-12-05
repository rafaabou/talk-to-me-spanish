import 'course_models.dart';

/// One phrase in an offline street/survival deck.
class StreetItem {
  final TriText text;
  final String note;
  final List<String> tags;

  const StreetItem(this.text, {this.note = '', this.tags = const []});

  factory StreetItem.fromJson(Map<String, dynamic> json) => StreetItem(
    TriText.fromJson(json),
    note: json['note'] as String? ?? '',
    tags: (json['tags'] as List? ?? const []).cast<String>(),
  );
}

/// A named group of [StreetItem]s (Airport, Emergency, Signs, ...).
class StreetCategory {
  final String id;
  final TriText title;
  final String emoji;
  final bool emergency;
  final List<StreetItem> items;

  const StreetCategory({
    required this.id,
    required this.title,
    required this.emoji,
    required this.items,
    this.emergency = false,
  });

  factory StreetCategory.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    return StreetCategory(
      id: id,
      title: TriText.fromJson(
        (json['title'] as Map?)?.cast<String, dynamic>() ?? const {},
      ),
      emoji: json['emoji'] as String? ?? '📌',
      emergency: json['emergency'] as bool? ?? id == 'survival_emergency',
      items:
          (json['items'] as List? ?? const [])
              .map(
                (e) => StreetItem.fromJson((e as Map).cast<String, dynamic>()),
              )
              .toList(),
    );
  }
}

class StreetKit {
  final List<StreetCategory> categories;
  const StreetKit(this.categories);

  factory StreetKit.fromJson(Map<String, dynamic> json) => StreetKit(
    (json['categories'] as List? ?? const [])
        .map((e) => StreetCategory.fromJson((e as Map).cast<String, dynamic>()))
        .toList(),
  );

  List<StreetCategory> get emergencyCategories =>
      categories.where((c) => c.emergency).toList();

  List<StreetItem> get emergencyItems =>
      emergencyCategories.expand((c) => c.items).toList();

  StreetCategory? byId(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }
}
