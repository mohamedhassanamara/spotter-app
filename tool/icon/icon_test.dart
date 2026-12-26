import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';
import 'package:spotter/features/companion/rig/mascot_view.dart';

/// Draws the app icon: `ICON=<out.png> flutter test tool/icon/icon_test.dart`, then `tool/icon/install.sh <out.png>`.
///
/// A plate that has been worked until it glows, and Spotter looking through the middle of it.
void main() {
  testWidgets('icon', (t) async {
    t.view.physicalSize = const Size(1024, 1024);
    t.view.devicePixelRatio = 1;
    final key = GlobalKey();
    await t.pumpWidget(MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: Stack(children: [
            const Positioned.fill(child: CustomPaint(painter: _Plate())),
            // The window in the plate.
            Center(
              child: ClipOval(
                child: Container(
                  width: 520,
                  height: 520,
                  decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -0.2), radius: 0.7, colors: [Color(0xFF3A2A20), Color(0xFF12100E)])),
                  child: const OverflowBox(
                    maxWidth: 1200,
                    maxHeight: 1200,
                    child: Padding(padding: EdgeInsets.only(top: 262), child: MascotView(concept: MascotConcept.blob, state: MascotState.idle, size: 860, animate: false)),
                  ),
                ),
              ),
            ),
            const Positioned.fill(child: CustomPaint(painter: _Rim())),
          ]),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 50));
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      File(Platform.environment['ICON']!).writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }, skip: Platform.environment['ICON'] == null);
}

class _Plate extends CustomPainter {
  const _Plate();
  @override
  void paint(Canvas canvas, Size s) {
    final o = s.center(Offset.zero);
    canvas.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.radial(o, 760, const [Color(0xFF4A2110), Color(0xFF17110D), Color(0xFF0C0B0A)], const [0, 0.72, 1]));
    const r = 440.0;
    canvas.drawCircle(o.translate(0, 26), r, Paint()..color = const Color(0xAA000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 34));
    canvas.drawCircle(o, r, Paint()..shader = ui.Gradient.linear(o.translate(-r * 0.7, -r * 0.7), o.translate(r * 0.7, r * 0.7), const [Color(0xFFFF9A55), Color(0xFFFF6A2B), Color(0xFFC93A0C)], const [0, 0.45, 1]));
    Paint line(Color c, double w) => Paint()..style = PaintingStyle.stroke..strokeWidth = w..color = c;
    canvas.drawCircle(o, r - 7, line(const Color(0x99FFD9B8), 8));
    canvas.drawCircle(o, r - 62, line(const Color(0x88701E05), 14));
    canvas.drawCircle(o, r - 72, line(const Color(0x55FFC79C), 5));
    // Four grips, cut through.
    for (var i = 0; i < 4; i++) {
      final a = math.pi / 2 * i + math.pi / 4;
      canvas.drawArc(Rect.fromCircle(center: o, radius: 323), a - 0.27, 0.54, false, line(const Color(0xFF1A0D07), 44)..strokeCap = StrokeCap.round);
      canvas.drawArc(Rect.fromCircle(center: o, radius: 325), a - 0.27, 0.54, false, line(const Color(0xFF0E0A08), 36)..strokeCap = StrokeCap.round);
    }
  }
  @override
  bool shouldRepaint(_Plate old) => false;
}

class _Rim extends CustomPainter {
  const _Rim();
  @override
  void paint(Canvas canvas, Size s) {
    final o = s.center(Offset.zero);
    final box = Rect.fromCircle(center: o, radius: 262);
    canvas.drawCircle(o, 262, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 26
      ..shader = const SweepGradient(colors: [Color(0xFFF6F1EA), Color(0xFFA39C94), Color(0xFFE8E2DA), Color(0xFF8D867E), Color(0xFFF6F1EA), Color(0xFFA39C94), Color(0xFFE8E2DA), Color(0xFF8D867E), Color(0xFFF6F1EA)]).createShader(box));
    canvas.drawCircle(o, 249, Paint()..style = PaintingStyle.stroke..strokeWidth = 4..color = const Color(0x99000000));
  }
  @override
  bool shouldRepaint(_Rim old) => false;
}
