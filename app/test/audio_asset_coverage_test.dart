import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mirrors `AudioService.audioKey`: every speaker button resolves to one clip.
String _clip(String text) {
  final hash = md5.convert(utf8.encode('es:${text.trim()}')).toString();
  return 'assets/audio/es_${hash.substring(0, 12)}.opus';
}

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  // The lesson pages are covered by tools/lint_audio_keys.py; this guards the
  // other screens whose buttons silently said "Audio no disponible".
  test('every speaker button outside lessons has a real clip', () {
    final missing = <String>[];

    void need(Object? value, String source) {
      if (value is! String || value.trim().isEmpty) return;
      if (!File(_clip(value)).existsSync()) {
        missing.add('$source: ${value.trim()}');
      }
    }

    void walk(Object? node, String source) {
      if (node is Map) {
        need(node['phrase'], source);
        for (final value in node.values) {
          walk(value, source);
        }
      } else if (node is List) {
        for (final value in node) {
          walk(value, source);
        }
      }
    }

    for (final path in [
      'assets/speech/fillers.json',
      'assets/speech/false_friends.json',
    ]) {
      final data = _json(path);
      for (final list in data.values.whereType<List>()) {
        for (final entry in list) {
          need((entry as Map)['es'], path);
        }
      }
    }
    for (final entry
        in (_json('assets/speech/reductions.json')['reductions'] as List)) {
      need((entry as Map)['formal'], 'reductions.formal');
      need(entry['casual'], 'reductions.casual');
    }
    for (final category
        in _json('assets/street/kit.json')['categories'] as List) {
      for (final item in (category as Map)['items'] as List) {
        // Street items are a flat TriText, not a nested "text" object.
        need((item as Map)['es'], 'street kit');
      }
    }
    for (final file
        in Directory('assets/culture').listSync().whereType<File>()) {
      walk(_json(file.path), 'culture');
    }

    expect(missing, isEmpty, reason: missing.join('\n'));
  });
}
