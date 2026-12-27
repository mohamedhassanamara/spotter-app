import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/companion/rig/mascot_painter.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';

// Dev preview: renders every concept × state to PNG sheets (OUT env var). Not part of the suite.
void main() {
  test('render sheets', () async {
    final out = Platform.environment['OUT'];
    if (out == null) return;
    for (final c in MascotConcept.values) {
      const cell = 220.0;
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      canvas.drawRect(const Rect.fromLTWH(0, 0, cell * 5, cell * 2 + 80), Paint()..color = AppColors.background);
      for (var i = 0; i < MascotState.values.length; i++) {
        final s = MascotState.values[i];
        canvas.save();
        canvas.translate((i % 5) * cell + 10, (i ~/ 5) * cell + 10);
        MascotPainter(concept: c, pose: MascotPose.of(s), rankColor: tierColors[3]).paint(canvas, const Size(cell - 20, cell - 20));
        canvas.restore();
      }
      for (var i = 0; i < MascotState.values.length; i++) {
        canvas.save();
        canvas.translate(i * 44.0 + 20, cell * 2 + 20);
        MascotPainter(concept: c, pose: MascotPose.of(MascotState.values[i]), rankColor: tierColors[3]).paint(canvas, const Size(32, 32));
        canvas.restore();
      }
      final img = await rec.endRecording().toImage((cell * 5).toInt(), (cell * 2 + 80).toInt());
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$out/${c.name}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    }
  });
}
