import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/ranks/presentation/rank_badge.dart';

/// Not a test: writes each rank's emblem as `emblem-<tier>.png` into the folder named by OUT, for draw.py. Run by make.sh.
void main() {
  test('emblems for the app icons', () async {
    for (final t in Tier.values) {
      final recorder = ui.PictureRecorder();
      EmblemPainter(tier: t, division: 0).paint(Canvas(recorder), const Size(1024, 1024));
      final image = await recorder.endRecording().toImage(1024, 1024);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${Platform.environment['OUT']}/emblem-${t.name}.png').writeAsBytesSync(png!.buffer.asUint8List());
    }
  });
}
