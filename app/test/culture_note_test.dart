import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talk_to_me_spanish/models/culture_note.dart';
import 'package:talk_to_me_spanish/screens/culture_screen.dart';
import 'package:talk_to_me_spanish/services/app_state.dart';
import 'package:talk_to_me_spanish/services/culture_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CultureKit drops incomplete notes', () {
    final kit = CultureKit.fromJson({
      'notes': [
        {
          'category': 'social',
          'title': {'es': 'Título', 'en': 'Title', 'ar': 'عنوان'},
          'body': {'es': 'Cuerpo', 'en': 'Body', 'ar': 'نص'},
        },
        {
          'category': 'social',
          'title': {'es': '', 'en': '', 'ar': ''},
          'body': {'es': 'Cuerpo', 'en': 'Body', 'ar': 'نص'},
        },
      ],
    });
    expect(kit.notes, hasLength(1));
  });

  test('the bundled culture deck is complete and trilingual', () async {
    final kit = await CultureRepository.instance.load();
    expect(kit.notes, hasLength(10));
    for (final n in kit.notes) {
      expect(n.title.tr('en').trim(), isNotEmpty, reason: n.title.es);
      expect(n.body.tr('en').trim(), isNotEmpty, reason: n.title.es);
      expect(n.body.tr('ar').trim(), isNotEmpty, reason: n.title.es);
      expect(n.category, anyOf('social', 'culture'));
    }
  });

  testWidgets('culture screen filters between social and culture notes', (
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
          child: const MaterialApp(home: CultureScreen()),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(find.text('Culture & etiquette'), findsOneWidget);
    expect(find.text('Two kisses when greeting'), findsOneWidget);
    await tester.tap(find.text('Culture').first);
    await tester.pumpAndSettle();
    expect(find.text('Two kisses when greeting'), findsNothing);
    expect(find.text('Meal times'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
