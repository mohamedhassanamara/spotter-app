import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/version.dart';

void main() {
  test('the version in the app is the version of the build', () {
    final m = RegExp(r'^version: (.+)\+(\d+)$', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!;
    expect(appVersion, '${m.group(1)} (${m.group(2)})');
  });
}
