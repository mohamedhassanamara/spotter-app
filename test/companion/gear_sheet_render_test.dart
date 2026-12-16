import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/companion/rig/mascot_painter.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';

/// Every piece of gear on every character draws (the pieces fit the blob and the robot too, not only the coach). With GEAR_SHEET
/// (a PNG path) the sheet is written out for review.
void main() {
  test('gear sheet', () async {
    final out = Platform.environment['GEAR_SHEET'];
    const cell = 200.0;
    final pieces = [null, ...StoreCatalog.cosmetics];
    final rows = [
      for (final c in MascotConcept.values) (c, null as String?),
      for (final c in MascotConcept.values) (c, 'mascot:olympian'),
    ];
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(Rect.fromLTWH(0, 0, cell * pieces.length, cell * rows.length), Paint()..color = const Color(0xFF15181D));
    for (var r = 0; r < rows.length; r++) {
      for (var k = 0; k < pieces.length; k++) {
        final p = pieces[k];
        final o = p == null
            ? MascotOutfit.none
            : switch (p.slot!) {
                CosmeticSlot.head => MascotOutfit(head: p.id),
                CosmeticSlot.neck => MascotOutfit(neck: p.id),
                CosmeticSlot.wrists => MascotOutfit(wrists: p.id),
                CosmeticSlot.back => MascotOutfit(back: p.id),
                CosmeticSlot.top => MascotOutfit(top: p.id),
                CosmeticSlot.skin => MascotOutfit(skin: p.id),
              };
        canvas.save();
        canvas.translate(k * cell + 10, r * cell + 10);
        MascotPainter(concept: rows[r].$1, pose: MascotPose.of(MascotState.idle), outfit: o.withSkin(rows[r].$2), effectT: 0.3).paint(canvas, const Size(cell - 20, cell - 20));
        canvas.restore();
      }
    }
    final img = await rec.endRecording().toImage((cell * pieces.length).toInt(), (cell * rows.length).toInt());
    if (out != null) {
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(out).writeAsBytesSync(png!.buffer.asUint8List());
    }
  });
}
