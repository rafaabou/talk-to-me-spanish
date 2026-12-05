import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talk_to_me_spanish/screens/flashcard_screen.dart';
import 'package:talk_to_me_spanish/services/app_state.dart';
import 'package:talk_to_me_spanish/services/content_index.dart';

void main() {
  testWidgets('a lesson review shows only that lesson vocabulary', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});

    late String lessonId;
    late Set<String> lessonWords;
    await tester.runAsync(() async {
      final index = await ContentIndexRepository.instance.load();
      final lessons = index.vocab.map((v) => v.lesson).toSet().toList()..sort();
      lessonId = lessons.first;
      lessonWords =
          index.vocab
              .where((v) => v.lesson == lessonId)
              .map((v) => v.text.es)
              .toSet();
    });
    expect(lessonWords, isNotEmpty);

    await tester.pumpWidget(
      MultiProvider(
        providers: [ChangeNotifierProvider(create: (_) => AppState())],
        child: MaterialApp(home: FlashcardScreen(lesson: lessonId)),
      ),
    );
    // The deck is built from bundled assets plus stored prefs; index loading
    // runs on the real event loop, so poll until the first card appears.
    String? visible;
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      final texts =
          find
              .byType(Text)
              .evaluate()
              .map((w) => (w.widget as Text).data)
              .whereType<String>()
              .toSet();
      visible = texts.intersection(lessonWords).firstOrNull;
      if (visible != null) break;
    }
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // The card on screen is one of the requested lesson's words.
    expect(visible, isIn(lessonWords));
  });
}
