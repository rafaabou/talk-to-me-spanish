import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:talk_to_me_spanish/models/course_models.dart';
import 'package:talk_to_me_spanish/services/content_index.dart';
import 'package:talk_to_me_spanish/services/listening_drill_service.dart';

IndexVocab _v(String es, String en, {String ar = ''}) =>
    IndexVocab('L', 0, TriText(es, en, ar));

void main() {
  test('builds prompts where the correct answer is always an option', () {
    final vocab = [
      _v('la casa', 'the house'),
      _v('el gato', 'the cat'),
      _v('el perro', 'the dog'),
      _v('la mesa', 'the table'),
      _v('el libro', 'the book'),
    ];
    final prompts = buildListeningPrompts(
      vocab,
      lang: 'en',
      count: 3,
      random: Random(1),
    );
    expect(prompts, hasLength(3));
    for (final p in prompts) {
      expect(p.options, contains(p.answer));
      expect(p.options.toSet(), hasLength(p.options.length));
      expect(p.options.length, 4);
    }
  });

  test('skips words whose translation is the same as the Spanish word', () {
    final vocab = [
      _v('pizza', 'pizza'),
      _v('la casa', 'the house'),
      _v('el gato', 'the cat'),
      _v('el perro', 'the dog'),
      _v('la mesa', 'the table'),
    ];
    final prompts = buildListeningPrompts(
      vocab,
      lang: 'en',
      count: 10,
      random: Random(2),
    );
    expect(prompts.map((p) => p.es), isNot(contains('pizza')));
  });

  test('returns nothing when there are too few usable words', () {
    expect(
      buildListeningPrompts([
        _v('la casa', 'the house'),
        _v('el gato', 'the cat'),
      ], lang: 'en'),
      isEmpty,
    );
  });

  test('uses the requested interface language for meanings', () {
    final vocab = [
      _v('la casa', 'the house', ar: 'البيت'),
      _v('el gato', 'the cat', ar: 'القط'),
      _v('el perro', 'the dog', ar: 'الكلب'),
      _v('la mesa', 'the table', ar: 'الطاولة'),
    ];
    final prompts = buildListeningPrompts(
      vocab,
      lang: 'ar',
      count: 1,
      random: Random(3),
    );
    expect(prompts.single.options, contains(prompts.single.answer));
    expect(prompts.single.answer, isNot('the house'));
  });
}
