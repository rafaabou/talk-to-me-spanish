import 'dart:math';
import 'content_index.dart';

/// One word-order exercise: rebuild [sentence] from its shuffled words.
class WordOrderPrompt {
  final String sentence;
  final List<String> words;
  final String meaning;

  const WordOrderPrompt({
    required this.sentence,
    required this.words,
    required this.meaning,
  });

  List<String> get answer => sentence.split(' ');
}

/// Builds word-order drills from short course examples and dialogue lines.
///
/// Local and deterministic: the words are the sentence's own tokens shuffled,
/// never generated text. Sentences outside 4-9 words are skipped so the drill
/// fits one screen and one breath.
List<WordOrderPrompt> buildWordOrderPrompts(
  List<IndexVocab> vocab,
  List<IndexDialogue> dialogue, {
  required String lang,
  int count = 8,
  Random? random,
}) {
  final rng = random ?? Random();
  final candidates = <String, String>{};
  for (final v in vocab) {
    final pt = v.example?.es.trim() ?? '';
    if (pt.isNotEmpty) candidates.putIfAbsent(pt, () => v.example!.tr(lang));
  }
  for (final d in dialogue) {
    final pt = d.text.es.trim();
    if (pt.isNotEmpty) candidates.putIfAbsent(pt, () => d.text.tr(lang));
  }

  final prompts = <WordOrderPrompt>[];
  final sentences = candidates.keys.toList()..shuffle(rng);
  for (final sentence in sentences) {
    final words = sentence.split(' ');
    if (words.length < 4 || words.length > 9) continue;
    final shuffled = [...words];
    // Guarantee the puzzle is not already solved by chance.
    do {
      shuffled.shuffle(rng);
    } while (_sameWords(shuffled, words));
    prompts.add(
      WordOrderPrompt(
        sentence: sentence,
        words: shuffled,
        meaning: candidates[sentence] ?? '',
      ),
    );
    if (prompts.length >= count) break;
  }
  return prompts;
}

bool _sameWords(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
