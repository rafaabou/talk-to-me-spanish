import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talk_to_me_spanish/models/course_models.dart';
import 'package:talk_to_me_spanish/screens/lesson_exercise_tile.dart';
import 'package:talk_to_me_spanish/services/app_state.dart';

Exercise _exercise(String type, String promptEs) => Exercise(
  type,
  TriText(promptEs, promptEs, promptEs),
  const [],
  'respuesta',
  const [],
  null,
  TriText('', '', ''),
);

Widget _app(Widget child) => MultiProvider(
  providers: [ChangeNotifierProvider(create: (_) => AppState())],
  child: MaterialApp(home: Scaffold(body: child)),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a translation exercise offers the English source to hear', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        ExerciseTile(
          'A1-01',
          0,
          _exercise('translation', '¿Cómo se dice \'to speak\' en español?'),
          'en',
          isDone: false,
          onToggleDone: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('to speak'), findsOneWidget);
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
  });

  testWidgets('a fill-in-the-blank exercise has no English source row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        ExerciseTile(
          'A1-01',
          0,
          _exercise('fill_blank', 'Completa: "Quiero ___ contigo."'),
          'en',
          isDone: false,
          onToggleDone: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // No English source row: the quoted text is a Spanish template.
    expect(find.byIcon(Icons.volume_up), findsNothing);
  });
}
