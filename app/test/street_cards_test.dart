import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talk_to_me_spanish/services/progress_service.dart';
import 'package:talk_to_me_spanish/services/street_cards_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('capture stores the card and queues it as a due FSRS card', () async {
    final card = await StreetCardsService.instance.add(
      es: '¿Qué onda, tío?',
      en: 'Hey, bro',
      ar: 'مرحبا يا صاحبي',
      note: 'heard at the bar',
    );

    expect(card.id.startsWith(StreetCardsService.idPrefix), isTrue);
    expect(card.es, '¿Qué onda, tío?');

    final all = await StreetCardsService.instance.all();
    expect(all.length, 1);
    expect(all.single.note, 'heard at the bar');

    final due = await ProgressService.instance.getDueFsrsCards();
    expect(due.containsKey(card.id), isTrue);
  });

  test('remove deletes the card but leaves other cards alone', () async {
    final first = await StreetCardsService.instance.add(es: 'primera');
    final second = await StreetCardsService.instance.add(es: 'segunda');

    await StreetCardsService.instance.remove(first.id);

    final all = await StreetCardsService.instance.all();
    expect(all.map((c) => c.id), [second.id]);
    expect(await StreetCardsService.instance.get(first.id), isNull);
  });

  test('capturing twice in the same millisecond keeps both cards', () async {
    final a = await StreetCardsService.instance.add(es: 'uno');
    final b = await StreetCardsService.instance.add(es: 'dos');
    expect(a.id, isNot(b.id));
    expect((await StreetCardsService.instance.all()).length, 2);
  });
}
