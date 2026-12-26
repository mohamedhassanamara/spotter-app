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
      final body = Raster(await Mesh.load('assets/three/body.bin'));
      for (var k = 0; k < 4; k++) {
        body.project(yaw: [0.0, .7, 3.1416, 2.3][k], scale: 900, edge: const Color(0xFF75716F), center: Offset(560 + k * 1020, 960), colors: [
          for (var i = 0; i < 20; i++) (k < 2 ? const {14, 15, 11, 1} : const {16, 17, 18, 13, 0}).contains(i) ? const Color(0xFFFF5A1F) : const Color(0xFF75716F), const Color(0xFF75716F), const Color(0xFF6A6664),
        ], surfaces: [for (var i = 0; i < 20; i++) (k < 2 ? const {14, 15, 11, 1} : const {16, 17, 18, 13, 0}).contains(i) ? Surface.ember : Surface.skin, Surface.skin, Surface.skin]);
        body.draw(c, light);
      }
      final sw = Stopwatch()..start();
      for (var i = 0; i < 60; i++) {
        body.project(yaw: i * .1, scale: 300, center: Offset.zero, colors: List.filled(22, Colors.white), surfaces: List.filled(22, Surface.skin));
      }
      debugPrint('body frame ${(sw.elapsedMicroseconds / 60).round()} µs');
      final img = await rec.endRecording().toImage(4100, 1920);
      File(out!).writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }, skip: out == null);
}
