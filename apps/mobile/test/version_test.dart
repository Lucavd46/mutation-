import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mutation/core/config.dart';
import 'package:mutation/core/uuid.dart';

void main() {
  test('La version affichée suit pubspec.yaml', () {
    final v = RegExp(r'^version: ([^+\s]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(kAppVersion, v);
  });
  test('Clé d\'idempotence : UUID v4 unique', () {
    final ids = {for (var i = 0; i < 100; i++) newUuid()};
    expect(ids, hasLength(100));
    expect(ids.every(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch), isTrue);
  });
}
