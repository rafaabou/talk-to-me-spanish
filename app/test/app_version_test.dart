import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('displayed app version matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml has no version: line');
    final version = match!.group(1);
    final source = File('lib/screens/account_screen.dart').readAsStringSync();
    expect(
      source,
      contains("const appVersionName = '$version';"),
      reason: 'About screen version must match pubspec.yaml ($version)',
    );
  });
}
