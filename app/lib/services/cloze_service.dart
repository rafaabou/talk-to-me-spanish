import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../models/course_models.dart';

/// A sentence with one target word masked (feature 31: cloze deletion
/// flashcards). Kept as a pure model + helpers so it can be unit tested and
/// rendered by the flashcard screen without any I/O.
class ClozeCard {
  final String key;
  final String sentence;
  final String target;
  final TriText? translation;

  const ClozeCard({
    required this.key,
    required this.sentence,
    required this.target,
    this.translation,
  });

  String get masked => maskWord(sentence, target);
}

/// Replaces the first case-insensitive occurrence of [target] with `____`.
/// Returns the sentence unchanged when [target] is empty or absent.
String maskWord(String sentence, String target) {
  final needle = target.trim();
  if (needle.isEmpty) return sentence;
  final at = sentence.toLowerCase().indexOf(needle.toLowerCase());
  if (at < 0) return sentence;
  return '${sentence.substring(0, at)}____'
      '${sentence.substring(at + needle.length)}';
}

/// The longest word with at least three letters, used when the caller does not
/// pick a target. Falls back to the whole trimmed sentence.
String longestWord(String sentence) {
  final words =
      sentence
          .split(RegExp(r'[^A-Za-zÀ-ÖØ-öø-ÿ]+'))
          .map((w) => w.trim())
          .where((w) => w.length > 2)
          .toList();
  if (words.isEmpty) return sentence.trim();
  words.sort((a, b) => b.length.compareTo(a.length));
  return words.first;
}

/// Builds a stable cloze card. The key is content-addressed so the same
/// sentence and target always map to the same FSRS entry.
ClozeCard buildCloze(String sentence, {String? target, TriText? translation}) {
  final chosen =
      (target != null && target.trim().isNotEmpty)
          ? target.trim()
          : longestWord(sentence);
  final digest = md5
      .convert(utf8.encode('$sentence|$chosen'))
      .toString()
      .substring(0, 12);
  return ClozeCard(
    key: 'cloze:$digest',
    sentence: sentence,
    target: chosen,
    translation: translation,
  );
}
