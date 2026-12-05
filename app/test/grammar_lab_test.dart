import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:talk_to_me_spanish/models/course_models.dart';
import 'package:talk_to_me_spanish/models/grammar_lab.dart';
import 'package:talk_to_me_spanish/services/content_index.dart';
import 'package:talk_to_me_spanish/services/gender_drill_service.dart';
import 'package:talk_to_me_spanish/services/speech_drill_repository.dart';

IndexVocab _v(String es, String en) => IndexVocab('L', 0, TriText(es, en, ''));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('gender comes from the stored article', () {
    final prompts = buildGenderPrompts(
      [
        _v('el libro', 'the book'),
        _v('la casa', 'the house'),
        _v('el gato', 'the cat'),
        _v('la mesa', 'the table'),
      ],
      lang: 'en',
      random: Random(1),
    );
    final byWord = {for (final p in prompts) p.es: p.feminine};
    expect(byWord['libro'], isFalse);
    expect(byWord['casa'], isTrue);
    expect(prompts.every((p) => !p.es.startsWith('el ')), isTrue);
  });

  test('gender drill skips words without an article', () {
    final prompts = buildGenderPrompts(
      [
        _v('tú', 'you'),
        _v('el pan', 'the bread'),
        _v('la agua', 'the water'),
        _v('un coche', 'a car'),
      ],
      lang: 'en',
      random: Random(2),
    );
    expect(prompts.map((p) => p.es), isNot(contains('tú')));
    // 'un coche' is masculine and should be included; only 'tú' skipped.
    expect(prompts.map((p) => p.es), contains('pan'));
    expect(prompts.map((p) => p.es), contains('agua'));
  });

  test('gender prompts stay balanced between the two answers', () {
    final vocab = [
      for (var i = 0; i < 20; i++) _v('el item$i', 'm$i'),
      for (var i = 0; i < 20; i++) _v('la cosa$i', 'f$i'),
    ];
    final prompts = buildGenderPrompts(
      vocab,
      lang: 'en',
      count: 10,
      random: Random(3),
    );
    expect(prompts.where((p) => p.feminine), hasLength(5));
    expect(prompts.where((p) => !p.feminine), hasLength(5));
  });

  test('FalseFriendKit drops entries with no meaning', () {
    final kit = FalseFriendKit.fromJson({
      'friends': [
        {
          'es': 'embarazada',
          'looksLike': 'embarrassed',
          'means': {'es': 'en estado', 'en': 'pregnant', 'ar': 'x'},
          'note': {'es': 'nota', 'en': 'note', 'ar': 'x'},
        },
        {
          'es': '',
          'looksLike': 'x',
          'means': {'es': 'x', 'en': 'x', 'ar': 'x'},
          'note': {},
        },
      ],
    });
    expect(kit.friends, hasLength(1));
  });

  test('the bundled false-friends deck is complete', () async {
    final kit = await SpeechDrillRepository.instance.loadFalseFriends();
    expect(kit.friends.length, greaterThanOrEqualTo(8));
    for (final f in kit.friends) {
      expect(f.es.trim(), isNotEmpty);
      expect(f.looksLike.trim(), isNotEmpty);
      expect(f.means.tr('en').trim(), isNotEmpty, reason: f.es);
      expect(f.note.tr('en').trim(), isNotEmpty, reason: f.es);
    }
  });
}
