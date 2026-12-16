import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/companion/rig/mascot_painter.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';
import 'package:spotter/features/companion/rig/mascot_skins.dart';

/// Writes a sheet of every character × special Spotter to SKIN_SHEET (a PNG path) for review. Skipped without it.
void main() {
  final out = Platform.environment['SKIN_SHEET'];
  // SKIN_CONCEPT=blob (or robot, coach): only that character, drawn bigger.
  final only = Platform.environment['SKIN_CONCEPT'];
  test('skin sheet', () async {
    final cell = only == null ? 220.0 : 360.0;
    final skins = <MascotSkin?>[null, ...MascotSkin.values];
    final rows = [for (final c in MascotConcept.values.where((c) => only == null || c.name == only)) for (final st in [MascotState.idle, MascotState.hyped]) (c, st)];
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(Rect.fromLTWH(0, 0, cell * skins.length, cell * rows.length), Paint()..color = const Color(0xFF15181D));
    for (var r = 0; r < rows.length; r++) {
      for (var k = 0; k < skins.length; k++) {
        canvas.save();
        canvas.translate(k * cell + 10, r * cell + 10);
        MascotPainter(concept: rows[r].$1, pose: MascotPose.of(rows[r].$2), outfit: MascotOutfit.none.withSkin(skins[k]?.id), effectT: 0.3)
            .paint(canvas, Size(cell - 20, cell - 20));
        canvas.restore();
      }
    }
    final img = await rec.endRecording().toImage((cell * skins.length).toInt(), (cell * rows.length).toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(out!).writeAsBytesSync(png!.buffer.asUint8List());
  }, skip: out == null);
}
