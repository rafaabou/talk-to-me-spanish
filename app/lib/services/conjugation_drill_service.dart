import 'dart:math';
import '../models/verb_models.dart';

/// One generated conjugation question: a verb, a tense, a person, and the
/// correct form plus plausible wrong forms taken from the same verb.
class ConjugationPrompt {
  final VerbInfo verb;
  final String tenseId;
  final String tenseLabel;
  final String person;
  final String answer;
  final List<String> options;

  const ConjugationPrompt({
    required this.verb,
    required this.tenseId,
    required this.tenseLabel,
    required this.person,
    required this.answer,
    required this.options,
  });
}

/// Builds conjugation drills entirely from the bundled verb table.
///
/// No generated Portuguese: every form is a stored conjugation. Distractors
/// come from other persons of the same verb so they share the tense ending
/// shape, which forces the learner to read, not pattern-match a suffix.
List<ConjugationPrompt> buildConjugationPrompts(
  VerbData data, {
  required String lang,
  int count = 10,
  Random? random,
}) {
  final rng = random ?? Random();
  final verbs = [...data.verbs]..shuffle(rng);
  final prompts = <ConjugationPrompt>[];
  for (final verb in verbs) {
    if (prompts.length >= count) break;
    final tenseIds = verb.tenses.keys.toList()..shuffle(rng);
    for (final tenseId in tenseIds) {
      if (prompts.length >= count) break;
      final forms = verb.tenses[tenseId] ?? const <String>[];
      if (forms.length != data.persons.length) continue;
      final personIndex = rng.nextInt(forms.length);
      final answer = forms[personIndex].trim();
      if (answer.isEmpty || answer.contains('/')) continue;

      final wrong = <String>{};
      for (var i = 0; i < forms.length; i++) {
        if (i == personIndex) continue;
        final form = forms[i].trim();
        if (form.isEmpty || form.contains('/') || form == answer) continue;
        wrong.add(form);
      }
      if (wrong.length < 3) continue;
      final options = [answer, ...(wrong.toList()..shuffle(rng)).take(3)]
        ..shuffle(rng);
      prompts.add(
        ConjugationPrompt(
          verb: verb,
          tenseId: tenseId,
          tenseLabel: _tenseLabel(data, tenseId, lang),
          person: data.persons[personIndex],
          answer: answer,
          options: options,
        ),
      );
    }
  }
  return prompts;
}

String _tenseLabel(VerbData data, String tenseId, String lang) {
  for (final tense in data.tenses) {
    if (tense.id != tenseId) continue;
    return switch (lang) {
      'ar' => tense.label.ar,
      'es' => tense.label.es,
      _ => tense.label.en,
    };
  }
  return tenseId;
}
