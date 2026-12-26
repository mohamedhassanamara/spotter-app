import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/three/mesh.dart';
import 'package:spotter/core/three/raster.dart';

/// Renders the models to a picture when SHEET is set: the fast way to look at them while working on them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Platform.environment['SHEET'];
  testWidgets('model sheet', (t) async {
    await t.runAsync(() async {
      final light = await Light.load();
      final rec = ui.PictureRecorder(), c = Canvas(rec);
      c.drawColor(const Color(0xFF0C0B0A), BlendMode.src);
      const m = [
        (Color(0xFF8C8880), Color(0xFF4A4743), Color(0xFF8C8880), Color(0xFF6B675F)),
        (Color(0xFF9A9AA2), Color(0xFF4B4C54), Color(0xFFD8D8E0), Color(0xFF7A7B84)),
        (Color(0xFFE08A4C), Color(0xFF6B3618), Color(0xFFFFC08A), Color(0xFFA85A2A)),
        (Color(0xFFE6EDF5), Color(0xFF5C6B7C), Color(0xFFFFFFFF), Color(0xFFA9BACB)),
        (Color(0xFFFFC93C), Color(0xFF7A4E0C), Color(0xFFFF7A3C), Color(0xFFE09A1E)),
        (Color(0xFFB9F2E6), Color(0xFF2C6A6E), Color(0xFF38E8D0), Color(0xFF7CCFC8)),
        (Color(0xFFD6DCFF), Color(0xFF3C3F86), Color(0xFF7FA8FF), Color(0xFF9AA0F0)),
        (Color(0xFFFFDC7A), Color(0xFF1E5B3C), Color(0xFF38E07C), Color(0xFF3FAE6C)),
        (Color(0xFFFFE9B8), Color(0xFF23318A), Color(0xFF4C7DFF), Color(0xFFFFB93C)),
        (Color(0xFFFF5A4C), Color(0xFF3A3238), Color(0xFFFF2A3C), Color(0xFF7A1420)),
      ];
      for (var i = 0; i < 10; i++) {
        final r = Raster(await Mesh.load('assets/three/emblem_$i.bin'));
        for (var k = 0; k < 2; k++) {
          final (a, b, g, d) = m[i];
          r.project(
            yaw: k == 0 ? 0 : -.6, pitch: k == 0 ? 0 : .15, scale: 150, sweep: .32, center: Offset(170 + (i % 5) * 330 + 0, 180 + (i ~/ 5) * 700 + k * 340),
            colors: [a, b, g, g, g, b, d], surfaces: const [Surface.metal, Surface.metal, Surface.gem, Surface.gem, Surface.gem, Surface.metal, Surface.metal]);
          r.draw(c, light);
        }
      }
      final body = Raster(await Mesh.load('assets/three/body.bin'));
      for (var k = 0; k < 4; k++) {
        body.project(yaw: [0.0, .7, 3.1416, 2.3][k], scale: 360, center: Offset(1900 + (k % 2) * 420, 380.0 + (k ~/ 2) * 720), colors: [
          for (var i = 0; i < 20; i++) const {13, 14, 15, 11, 1}.contains(i) ? const Color(0xFFFF6A2B) : const Color(0xFFB9AFA2), const Color(0xFF8A8278), const Color(0xFF6C655C),
        ], surfaces: [for (var i = 0; i < 20; i++) const {13, 14, 15, 11, 1}.contains(i) ? Surface.ember : Surface.skin, Surface.skin, Surface.skin]);
        body.draw(c, light);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 60; i++) {
        body.project(yaw: i * .1, scale: 300, center: Offset.zero, colors: List.filled(22, Colors.white), surfaces: List.filled(22, Surface.skin));
      }
      debugPrint('body frame ${(sw.elapsedMicroseconds / 60).round()} µs');
      final img = await rec.endRecording().toImage(2540, 1440);
      File(out!).writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }, skip: out == null);
}
