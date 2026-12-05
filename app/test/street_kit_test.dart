import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talk_to_me_spanish/models/street_kit.dart';
import 'package:talk_to_me_spanish/screens/street_kit_screen.dart';
import 'package:talk_to_me_spanish/services/app_state.dart';
import 'package:talk_to_me_spanish/services/street_kit_repository.dart';

Future<void> _open(
  WidgetTester tester, {
  bool emergency = false,
  Map<String, Object> prefs = const {},
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  await tester.runAsync(() async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [ChangeNotifierProvider(create: (_) => AppState())],
        child: MaterialApp(home: StreetKitScreen(emergencyOnly: emergency)),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 400));
  });
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('street categories and emergency cards offer a speaker', (
    tester,
  ) async {
    await _open(tester);
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.volume_up), findsWidgets);
  });

  testWidgets('emergency deck offers a speaker', (tester) async {
    await _open(tester, emergency: true);
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.volume_up), findsWidgets);
  });

  testWidgets('emergency cards show the English and Arabic lines', (
    tester,
  ) async {
    await _open(tester, emergency: true);
    expect(tester.takeException(), isNull);
    expect(find.text('Help!'), findsOneWidget);
    expect(find.text('النجدة!'), findsOneWidget);
  });

  testWidgets('emergency cards follow the Arabic interface language', (
    tester,
  ) async {
    await _open(tester, emergency: true, prefs: {'ui_lang': 'ar'});
    expect(tester.takeException(), isNull);
    expect(find.text('النجدة!'), findsOneWidget);
    expect(find.text('Help!'), findsNothing);
  });

  test('StreetKit parses categories and separates emergency decks', () {
    final kit = StreetKit.fromJson({
      'categories': [
        {
          'id': 'survival',
          'emoji': '🚇',
          'title': {'es': 'Metro', 'en': 'Metro', 'ar': 'المترو'},
          'items': [
            {'es': '¿Dónde compro el billete?', 'en': 'Where?', 'ar': 'أين؟'},
          ],
        },
        {
          'id': 'survival_emergency',
          'emoji': '🚨',
          'emergency': true,
          'title': {'es': 'Emergencia', 'en': 'Emergency', 'ar': 'طوارئ'},
          'items': [
            {'es': 'Necesito ayuda.', 'en': 'Help.', 'ar': 'مساعدة.'},
          ],
        },
      ],
    });

    expect(kit.categories.length, 2);
    expect(kit.byId('survival')!.title.tr('en'), 'Metro');
    expect(kit.emergencyCategories.single.id, 'survival_emergency');
    expect(kit.emergencyItems.single.text.es, 'Necesito ayuda.');
  });

  test('the bundled street kit loads with usable content', () async {
    final kit = await StreetKitRepository.instance.load();
    expect(kit.categories, hasLength(8));
    expect(kit.categories.fold<int>(0, (n, c) => n + c.items.length), 43);
    expect(kit.emergencyItems.length, 5);
    expect(kit.byId('survival_airport'), isNotNull);
    expect(kit.byId('survival_emergency'), isNotNull);
    for (final category in kit.categories) {
      expect(category.items, isNotEmpty, reason: category.id);
      for (final item in category.items) {
        expect(item.text.es.trim(), isNotEmpty, reason: category.id);
      }
    }
  });

  test('airport deck contains the check-in phrase', () async {
    final kit = await StreetKitRepository.instance.load();
    final airport = kit.byId('survival_airport')!;
    expect(
      airport.items.any((i) => i.text.es == '¿Dónde está el check-in?'),
      isTrue,
    );
    expect(
      airport.items.any((i) => i.text.ar == 'أين مكتب تسجيل الوصول؟'),
      isTrue,
    );
  });
}
