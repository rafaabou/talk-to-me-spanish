import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talk_to_me_spanish/models/verb_models.dart';
import 'package:talk_to_me_spanish/screens/conjugation_drill_screen.dart';
import 'package:talk_to_me_spanish/services/app_state.dart';
import 'package:talk_to_me_spanish/services/conjugation_drill_service.dart';

VerbData _data() {
  final persons = ['eu', 'você', 'ele/ela', 'nós', 'vocês', 'eles/elas'];
  final tenses = [
    TenseInfo('present', TriTextLabel('Presente', 'Present', 'المضارع')),
    TenseInfo('future', TriTextLabel('Futuro', 'Future', 'المستقبل')),
  ];
  final verbs = [
    VerbInfo('falar', 'to speak', 'يتكلم', '-ar', false, {
      'present': ['falo', 'fala', 'fala', 'falamos', 'falam', 'falam'],
      'future': [
        'falarei',
        'falará',
        'falará',
        'falaremos',
        'falarão',
        'falarão',
      ],
    }),
    VerbInfo('comer', 'to eat', 'يأكل', '-er', false, {
      'present': ['como', 'come', 'come', 'comemos', 'comem', 'comem'],
      'future': [
        'comerei',
        'comerá',
        'comerá',
        'comeremos',
        'comerão',
        'comerão',
      ],
    }),
    VerbInfo('abrir', 'to open', 'يفتح', '-ir', false, {
      'present': ['abro', 'abre', 'abre', 'abrimos', 'abrem', 'abrem'],
      'future': [
        'abrirei',
        'abrirá',
        'abrirá',
        'abriremos',
        'abrirão',
        'abrirão',
      ],
    }),
    VerbInfo('ir', 'to go', 'يذهب', 'irregular', false, {
      'present': ['vou', 'vai', 'vai', 'vamos', 'vão', 'vão'],
      'future': ['irei', 'irá', 'irá', 'iremos', 'irão', 'irão'],
    }),
  ];
  return VerbData(tenses, persons, const {}, verbs);
}

void main() {
  test('conjugation prompts always contain their own answer', () {
    final prompts = buildConjugationPrompts(
      _data(),
      lang: 'en',
      count: 8,
      random: Random(1),
    );
    expect(prompts, isNotEmpty);
    for (final p in prompts) {
      expect(p.options, contains(p.answer));
      expect(p.options.toSet().length, p.options.length);
      expect(p.options, hasLength(4));
      expect(p.answer.contains('/'), isFalse);
      expect(p.person, isNotEmpty);
      expect(p.tenseLabel, isNotEmpty);
    }
  });

  test('conjugation distractors keep the tense, only the person changes', () {
    final prompts = buildConjugationPrompts(
      _data(),
      lang: 'en',
      count: 10,
      random: Random(2),
    );
    for (final p in prompts) {
      final forms = p.verb.tenses[p.tenseId]!;
      for (final option in p.options) {
        expect(forms, contains(option), reason: '${p.verb.inf} ${p.tenseId}');
      }
    }
  });

  test('conjugation drill caps the session length', () {
    final prompts = buildConjugationPrompts(
      _data(),
      lang: 'es',
      count: 3,
      random: Random(3),
    );
    expect(prompts, hasLength(3));
    expect(prompts.first.tenseLabel, anyOf('Presente', 'Futuro'));
  });

  testWidgets('conjugation drill loads the bundled verbs and offers answers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'ui_lang': 'en'});
    await tester.runAsync(() async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>(
          create: (_) => AppState(),
          child: const MaterialApp(home: ConjugationDrillScreen()),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();
    expect(find.text('Conjugation drill'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNWidgets(4));
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
