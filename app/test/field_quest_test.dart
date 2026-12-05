import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talk_to_me_spanish/services/field_quest_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('toggle marks a quest done and back again', () async {
    expect(await FieldQuestService.instance.done(), isEmpty);

    final nowDone = await FieldQuestService.instance.toggle('padaria');
    expect(nowDone, isTrue);
    expect(
      (await FieldQuestService.instance.done()).contains('padaria'),
      isTrue,
    );

    final undone = await FieldQuestService.instance.toggle('padaria');
    expect(undone, isFalse);
    expect(await FieldQuestService.instance.done(), isEmpty);
  });

  test('unknown quest ids are ignored', () async {
    expect(await FieldQuestService.instance.toggle('nope'), isFalse);
    expect(await FieldQuestService.instance.done(), isEmpty);
  });

  test('quests carry trilingual titles', () {
    for (final q in FieldQuestService.quests) {
      expect(q.titleEs, isNotEmpty);
      expect(q.titleEn, isNotEmpty);
      expect(q.titleAr, isNotEmpty);
    }
  });
}
