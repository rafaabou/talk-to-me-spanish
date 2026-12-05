import 'course_models.dart';

/// One formal ↔ casual pair of a Brazilian Portuguese connected-speech
/// tendency (feature 11). Text only: the casual form is never generated, it is
/// curated and reviewed by a human.
class Reduction {
  final String formal;
  final String casual;
  final List<String> tags;
  final TriText explanation;

  const Reduction({
    required this.formal,
    required this.casual,
    required this.explanation,
    this.tags = const [],
  });

  factory Reduction.fromJson(Map<String, dynamic> json) => Reduction(
    formal: json['formal'] as String? ?? '',
    casual: json['casual'] as String? ?? '',
    tags: (json['tags'] as List? ?? const []).cast<String>(),
    explanation: TriText.fromJson(
      (json['explanation'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
  );

  bool get usable => formal.trim().isNotEmpty && casual.trim().isNotEmpty;
}

class ReductionKit {
  final List<Reduction> reductions;
  const ReductionKit(this.reductions);

  factory ReductionKit.fromJson(Map<String, dynamic> json) => ReductionKit(
    (json['reductions'] as List? ?? const [])
        .map((e) => Reduction.fromJson((e as Map).cast<String, dynamic>()))
        .where((r) => r.usable)
        .toList(),
  );
}

/// One spoken hesitation marker (feature 26). Knowing the fillers keeps a
/// learner from freezing when they lose a word mid-sentence.
class Filler {
  final String es;
  final String en;
  final String ar;
  final TriText note;

  const Filler({
    required this.es,
    required this.en,
    required this.ar,
    required this.note,
  });

  factory Filler.fromJson(Map<String, dynamic> json) => Filler(
    es: json['es'] as String? ?? '',
    en: json['en'] as String? ?? '',
    ar: json['ar'] as String? ?? '',
    note: TriText.fromJson(
      (json['note'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
  );

  bool get usable => es.trim().isNotEmpty;
}

class FillerKit {
  final List<Filler> fillers;
  const FillerKit(this.fillers);

  factory FillerKit.fromJson(Map<String, dynamic> json) => FillerKit(
    (json['fillers'] as List? ?? const [])
        .map((e) => Filler.fromJson((e as Map).cast<String, dynamic>()))
        .where((f) => f.usable)
        .toList(),
  );
}
