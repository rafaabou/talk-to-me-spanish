import 'package:flutter_test/flutter_test.dart';
import 'package:talk_to_me_spanish/services/cloze_service.dart';

void main() {
  test('maskWord replaces the first match and keeps the rest', () {
    expect(
      maskWord('Eu gostaria de pedir a conta, por favor', 'conta'),
      'Eu gostaria de pedir a ____, por favor',
    );
  });

  test('maskWord is case-insensitive and handles accents', () {
    expect(maskWord('O café está quente', 'CAFÉ'), 'O ____ está quente');
  });

  test('maskWord returns the sentence when the target is missing', () {
    expect(maskWord('Tudo bem', 'xyz'), 'Tudo bem');
    expect(maskWord('Tudo bem', ''), 'Tudo bem');
  });

  test('longestWord picks the longest content word', () {
    expect(longestWord('Eu quero um café'), 'quero');
    expect(longestWord('Oi'), 'Oi');
  });

  test('buildCloze uses a stable content-addressed key', () {
    final a = buildCloze('Eu quero um café', target: 'café');
    final b = buildCloze('Eu quero um café', target: 'café');
    expect(a.key, b.key);
    expect(a.key.startsWith('cloze:'), isTrue);
    expect(a.masked, 'Eu quero um ____');
  });
}
