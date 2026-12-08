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
  String? initialCategoryId,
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
        child: MaterialApp(
          home: StreetKitScreen(initialCategoryId: initialCategoryId),
        ),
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

  testWidgets('emergency tab shows the English and Arabic lines', (
    tester,
  ) async {
    await _open(tester, initialCategoryId: 'survival_emergency');
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.volume_up), findsWidgets);
    expect(find.text('Help!'), findsOneWidget);
    expect(find.text('النجدة!'), findsOneWidget);
  });

  testWidgets('emergency tab follows the Arabic interface language', (
    tester,
  ) async {
    await _open(
      tester,
      initialCategoryId: 'survival_emergency',
      prefs: {'ui_lang': 'ar'},
    );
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
    expect(kit.categories, hasLength(13));
    expect(kit.categories.fold<int>(0, (n, c) => n + c.items.length), 279);
    expect(kit.emergencyItems.length, 5);
    expect(kit.byId('survival_airport'), isNotNull);
    expect(kit.byId('survival_emergency'), isNotNull);
    expect(kit.byId('rental_call'), isNotNull);
    expect(kit.byId('rental_visit'), isNotNull);
    expect(kit.byId('rental_deal'), isNotNull);
    expect(kit.byId('rental_home'), isNotNull);
    expect(kit.byId('rental_terms'), isNotNull);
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

  test('rental decks cover the visit and the house dictionary', () async {
    final kit = await StreetKitRepository.instance.load();
    final visit = kit.byId('rental_visit')!;
    expect(visit.items, hasLength(56));
    expect(
      visit.items.any(
        (i) => i.text.es == '¿Puedo ver la habitación y el piso, por favor?',
      ),
      isTrue,
    );
    final home = kit.byId('rental_home')!;
    expect(home.items, hasLength(62));
    expect(home.items.any((i) => i.text.es == 'habitación'), isTrue);
  });
}
