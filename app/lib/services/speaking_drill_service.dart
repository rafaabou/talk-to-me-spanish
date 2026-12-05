import 'dart:math';
import 'content_index.dart';

/// One shadowing prompt: repeat [es] aloud and get a pronunciation score.
class ShadowPrompt {
  final String es;
  final String meaning;

  const ShadowPrompt({required this.es, required this.meaning});
}

/// Picks short dialogue lines that make good repeat-aloud material.
///
/// Pure so the drill is testable without the mic or widgets. Very long lines
/// are skipped: shadowing works best in one breath.
List<ShadowPrompt> buildShadowingPrompts(
  List<IndexDialogue> dialogue, {
  required String lang,
  int count = 12,
  Random? random,
}) {
  final rng = random ?? Random();
  final pool =
      dialogue.where((d) {
          final es = d.text.es.trim();
          return es.isNotEmpty && es.length <= 60 && es.split(' ').length >= 2;
        }).toList()
        ..shuffle(rng);
  final prompts = <ShadowPrompt>[];
  final seen = <String>{};
  for (final d in pool) {
    final es = d.text.es.trim();
    if (!seen.add(es)) continue;
    prompts.add(ShadowPrompt(es: es, meaning: d.text.tr(lang).trim()));
    if (prompts.length >= count) break;
  }
  return prompts;
}

/// How many speaking seconds an attempt is worth.
///
/// Wall-clock duration is capped so an idle mic left open does not inflate the
/// daily goal, and floored so a quick correct line still counts.
int speakingSecondsFor(Duration elapsed) => elapsed.inSeconds.clamp(1, 60);
