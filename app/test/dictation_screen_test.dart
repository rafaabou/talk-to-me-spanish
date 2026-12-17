import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talk_to_me_spanish/screens/dictation_screen.dart';
import 'package:talk_to_me_spanish/services/app_state.dart';
import 'package:talk_to_me_spanish/services/sentence_listening_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dictation matching ignores case, spacing and final punctuation', () {
    expect(
      dictationMatches(
        '  ¡buenos   DÍAS! vamos a aprender el alfabeto ',
        '¡Buenos días! Vamos a aprender el alfabeto.',
      ),
      isTrue,
    );
    expect(dictationMatches('buenos días', 'Buenas noches.'), isFalse);
  });

  testWidgets('checking a typed answer scores it and moves on', (tester) async {
    SharedPreferences.setMockInitialValues({'ui_lang': 'es'});
    final sentences = [
      SentencePair(
        level: 'A1',
        lesson: 'A1-01',
        es: '¡Buenos días! Vamos a aprender el alfabeto.',
        en: "Good morning! Let's learn the alphabet.",
        ar: 'صباح الخير! دعونا نتعلم الأبجدية.',
      ),
      SentencePair(
        level: 'A1',
        lesson: 'A1-01',
        es: 'No, es fácil.',
        en: "No, it's easy.",
        ar: 'لا، إنه سهل.',
      ),
    ];
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>(
        create: (_) => AppState(),
        child: MaterialApp(
          home: DictationScreen(sentences: sentences, shuffle: false),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.byType(TextField),
      '¡buenos días! vamos a aprender el alfabeto',
    );
    await tester.tap(find.text('Comprobar'));
    await tester.pump();
    expect(find.text('¡Correcto!'), findsOneWidget);
    expect(
      find.text('¡Buenos días! Vamos a aprender el alfabeto.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Siguiente frase'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.tap(find.text('Comprobar'));
    await tester.pump();
    expect(find.text('No es eso.'), findsOneWidget);
  });
}
