import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talk_to_me_spanish/screens/listen_all_screen.dart';
import 'package:talk_to_me_spanish/services/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the level filters and narrows the sentence count', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'ui_lang': 'es'});
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>(
        create: (_) => AppState(),
        child: const MaterialApp(home: ListenAllScreen()),
      ),
    );
    // The sentence list is a bundled JSON asset, so real I/O must run before
    // the frame that shows the filters.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Escuchar todas las frases'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Todo'), findsOneWidget);
    for (final level in ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']) {
      expect(find.widgetWithText(ChoiceChip, level), findsOneWidget);
    }
    expect(find.textContaining('1594 frases'), findsOneWidget);
    expect(find.text('Escuchar ahora'), findsOneWidget);
    expect(
      find.text('¡Buenos días! Vamos a aprender el alfabeto.'),
      findsOneWidget,
    );
    expect(
      find.text("Good morning! Let's learn the alphabet."),
      findsOneWidget,
    );
    expect(find.text('صباح الخير! دعونا نتعلم الأبجدية.'), findsOneWidget);
    expect(find.textContaining('Difíciles (0)'), findsOneWidget);
    expect(find.textContaining('0/1594'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.radio_button_unchecked).first);
    await tester.pump();
    expect(find.textContaining('1/1594'), findsOneWidget);

    // Starting shows the current phrase in a pinned card as well as the list.
    await tester.tap(find.text('Escuchar ahora'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    expect(
      find.text('¡Buenos días! Vamos a aprender el alfabeto.'),
      findsNWidgets(2),
    );
    expect(
      find.text("Good morning! Let's learn the alphabet."),
      findsNWidgets(3),
    ); // pinned card + list row + player-bar title (English track playing)
    expect(find.text('صباح الخير! دعونا نتعلم الأبجدية.'), findsNWidgets(2));
    expect(find.byIcon(Icons.bedtime_outlined), findsOneWidget);
    expect(find.text('1×'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'A1'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('260 frases'), findsOneWidget);
    expect(find.textContaining('1594 frases'), findsNothing);
    expect(
      find.text('¡Buenos días! Vamos a aprender el alfabeto.'),
      findsOneWidget,
    );
    expect(
      find.text("Good morning! Let's learn the alphabet."),
      findsOneWidget,
    );
    expect(find.text('صباح الخير! دعونا نتعلم الأبجدية.'), findsOneWidget);
    expect(find.text('Aleatorio'), findsNothing);
    expect(find.text('Dictado'), findsNothing);
    expect(find.text('Exportar audio'), findsNothing);
  });
}
