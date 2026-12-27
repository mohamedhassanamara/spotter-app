import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/settings/presentation/settings_screen.dart';

void main() {
  test('Settings shows the version that is built', () {
    final version = RegExp(r'^version: ([\d.]+)\+', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(appVersion, version);
  });
}
