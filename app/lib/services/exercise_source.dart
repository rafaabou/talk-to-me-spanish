/// The English phrase that a translation or writing exercise asks the learner
/// to translate, e.g. `¿Cómo se dice 'to speak' en español?` yields
/// `to speak`.
///
/// The prompt text differs per interface language, so the phrase is always
/// read from the Spanish prompt, where the course keeps the quoted source.
library;

final RegExp _doubleQuoted = RegExp('"([^"\\n]{2,120})"|“([^”\\n]{2,120})”');
final RegExp _singleQuoted = RegExp("'([^'\\n]{2,120})'|‘([^’\\n]{2,120})’");

String? exerciseEnglishSource(String prompt) {
  final match =
      _doubleQuoted.firstMatch(prompt) ?? _singleQuoted.firstMatch(prompt);
  if (match == null) return null;
  final text = (match.group(1) ?? match.group(2) ?? '').trim();
  // A blank marks a Spanish template ("Quiero ___ contigo."), not an
  // English sentence to translate.
  if (text.contains('___')) return null;
  if (!RegExp('[A-Za-z]').hasMatch(text)) return null;
  return text;
}
