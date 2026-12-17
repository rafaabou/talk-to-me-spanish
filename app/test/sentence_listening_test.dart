import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:talk_to_me_spanish/services/audio_service.dart';
import 'package:talk_to_me_spanish/services/playlist_audio_controller.dart';
import 'package:talk_to_me_spanish/services/sentence_listening_service.dart';

SentencePair _pair(String es, String en) =>
    SentencePair(level: 'A1', lesson: 'A1-01', es: es, en: en);

List<String> _kinds(List<PlaylistTrack> tracks) => [
  for (final track in tracks)
    track.asset.startsWith('assets/audio/en_') ? 'en' : 'es',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled sentence list covers every level', () async {
    final all = await SentenceListeningRepository.instance.load();
    expect(all, hasLength(1594));
    for (final level in ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']) {
      expect(sentencesForLevel(all, level), isNotEmpty, reason: level);
    }
    for (final sentence in all) {
      expect(sentence.es.trim(), isNotEmpty);
      expect(sentence.en.trim(), isNotEmpty);
      expect(sentence.ar.trim(), isNotEmpty);
    }
  });

  test('every sentence has both Portuguese and English audio', () async {
    final all = await SentenceListeningRepository.instance.load();
    final missing = <String>[];
    for (final sentence in all) {
      for (final (lang, text) in [('es', sentence.es), ('en', sentence.en)]) {
        final asset = 'assets/audio/${AudioService.audioKey(text, lang)}';
        if (!File(asset).existsSync()) missing.add(asset);
      }
    }
    expect(missing, isEmpty, reason: missing.take(10).join('\n'));
  });

  test('one repeat plays English, Portuguese, English', () {
    expect(
      _kinds(buildSentencePlaylist([_pair('Hola', 'Hello')], repeats: 1)),
      ['en', 'es', 'en'],
    );
  });

  test('two repeats put English half-way and at the end', () {
    expect(
      _kinds(buildSentencePlaylist([_pair('Hola', 'Hello')], repeats: 2)),
      ['en', 'es', 'en', 'es', 'en'],
    );
  });

  test('three repeats put English after the second Portuguese pass', () {
    expect(
      _kinds(buildSentencePlaylist([_pair('Hola', 'Hello')], repeats: 3)),
      ['en', 'es', 'es', 'en', 'es', 'en'],
    );
  });

  test('ten repeats put English at the fifth pass and at the end', () {
    final kinds = _kinds(
      buildSentencePlaylist([_pair('Hola', 'Hello')], repeats: 10),
    );
    expect(kinds, hasLength(13));
    expect(kinds, [
      'en',
      ...List.filled(5, 'es'),
      'en',
      ...List.filled(5, 'es'),
      'en',
    ]);
  });

  test('each sentence keeps its own pattern', () {
    final tracks = buildSentencePlaylist([
      _pair('Hola', 'Hello'),
      _pair('Adiós', 'Bye'),
    ], repeats: 1);
    expect(tracks.map((t) => t.title), [
      'Hello',
      'Hola',
      'Hello',
      'Bye',
      'Adiós',
      'Bye',
    ]);
  });

  test('repeat count is clamped to one..ten', () {
    final one = buildSentencePlaylist([_pair('Hola', 'Hello')], repeats: 0);
    expect(one, hasLength(3));
    final ten = buildSentencePlaylist([_pair('Hola', 'Hello')], repeats: 99);
    expect(ten, hasLength(13));
  });

  test('pattern length matches the built playlist', () {
    for (final n in [1, 2, 3, 7, 10]) {
      final tracks = buildSentencePlaylist([
        _pair('Hola', 'Hello'),
      ], repeats: n);
      expect(tracks, hasLength(sentencePatternLength(n)), reason: '$n');
    }
  });

  test('level filter only keeps that level', () async {
    final all = await SentenceListeningRepository.instance.load();
    final a1 = sentencesForLevel(all, 'A1');
    expect(a1, hasLength(260));
    expect(a1.every((s) => s.level == 'A1'), isTrue);
    expect(sentencesForLevel(all, null), same(all));
  });

  test('difficult sentence key carries the level and text', () {
    final key = difficultSentenceKey(_pair('Hola', 'Hello'));
    expect(key, startsWith(difficultSentencePrefix));
    expect(key, contains('A1'));
    expect(key, contains('Hola'));
  });
}
