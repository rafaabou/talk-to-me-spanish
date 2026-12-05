import 'dart:math';
import 'content_index.dart';

/// One ear-training question: hear [pt], pick the meaning.
class ListeningPrompt {
  final String es;
  final String ipa;
  final String answer;
  final List<String> options;

  const ListeningPrompt({
    required this.es,
    required this.answer,
    required this.options,
    this.ipa = '',
  });
}

/// Builds meaning-matching listening questions from the course vocabulary.
///
/// Pure function so the drill logic is testable without audio or widgets.
/// Words whose translation repeats the Portuguese word (or is missing) are
/// skipped: they would give the answer away or produce an empty option.
List<ListeningPrompt> buildListeningPrompts(
  List<IndexVocab> vocab, {
  required String lang,
  int count = 10,
  int optionCount = 4,
  Random? random,
}) {
  final rng = random ?? Random();
  final pool = <String>{};
  final usable = <IndexVocab>[];
  for (final v in vocab) {
    final meaning = v.text.tr(lang).trim();
    final pt = v.text.es.trim();
    if (pt.isEmpty || meaning.isEmpty || meaning == pt) continue;
    if (pt.length > 40) continue;
    usable.add(v);
    pool.add(meaning);
  }
  if (usable.length < optionCount) return const [];
  final greetings = pool.toList()..shuffle(rng);
  usable.shuffle(rng);

  final prompts = <ListeningPrompt>[];
  for (final v in usable) {
    if (prompts.length >= count) break;
    final answer = v.text.tr(lang).trim();
    final distractors = <String>[];
    for (final candidate in greetings) {
      if (candidate == answer || distractors.contains(candidate)) continue;
      distractors.add(candidate);
      if (distractors.length == optionCount - 1) break;
    }
    if (distractors.length < optionCount - 1) continue;
    final options = [answer, ...distractors]..shuffle(rng);
    prompts.add(
      ListeningPrompt(
        es: v.text.es.trim(),
        ipa: v.ipa,
        answer: answer,
        options: options,
      ),
    );
  }
  return prompts;
}
