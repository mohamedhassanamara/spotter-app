import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every vibration goes through the haptic vocabulary (lib/core/haptics.dart), so the same kind of moment always feels the same.
/// A direct `HapticFeedback` call anywhere else fails this test: pick the word that fits, or add one to the vocabulary.
void main() {
  test('no direct HapticFeedback outside lib/core/haptics.dart', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path == 'lib/core/haptics.dart') continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (lines[i].contains('HapticFeedback.')) offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(offenders, isEmpty, reason: 'Use Haptics.select / tap / success / milestone (or a pattern):\n${offenders.join('\n')}');
  });
}
