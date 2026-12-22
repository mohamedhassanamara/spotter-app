import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/theme/flame_palette.dart';
import 'flame.dart';

/// A · Realistic and B · Stylized ([flat]): two looks of `shaders/flame.frag`. The program is loaded once for the app; until then (a few milliseconds, once) nothing is drawn.
class ShaderFlame extends StatefulWidget {
  const ShaderFlame({super.key, required this.fire, required this.height, this.flat = false});
  final FlameController fire;
  final bool flat;
  final double height;

  static Future<ui.FragmentProgram>? _loading;
  static ui.FragmentProgram? _program;

  static Future<void> preload() async => _program ??= await (_loading ??= ui.FragmentProgram.fromAsset('shaders/flame.frag'));

  @override
  State<ShaderFlame> createState() => _ShaderFlameState();
}

class _ShaderFlameState extends State<ShaderFlame> {
  ui.FragmentShader? _shader = ShaderFlame._program?.fragmentShader();

  @override
  void initState() {
    super.initState();
    if (_shader == null) {
      ShaderFlame.preload().then((_) {
        if (mounted) setState(() => _shader = ShaderFlame._program!.fragmentShader());
      });
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.infinite, painter: _shader == null ? null : _ShaderPainter(_shader!, widget.fire, widget.height, widget.flat, MediaQuery.devicePixelRatioOf(context)));
}

class _ShaderPainter extends CustomPainter {
  _ShaderPainter(this.shader, this.fire, this.height, this.flat, this.ratio) : super(repaint: fire);
  final ui.FragmentShader shader;
  final FlameController fire;
  final double height, ratio;
  final bool flat;

  @override
  void paint(Canvas canvas, Size size) {
    if (fire.ignite <= 0) return;
    // Room around the box for the glow.
    final r = Rect.fromLTRB(-size.width * 0.35, -size.height * 0.18, size.width * 1.35, size.height * 1.08);
    var i = 0;
    void f(double v) => shader.setFloat(i++, v);
    f(r.width);
    f(r.height);
    f(fire.time);
    f(fire.ignite);
    f(fire.flare);
    f(height < 60 ? 0.6 : 1);
    f(flat ? 1 : 0);
    f(0.8 / (r.height * ratio));
    for (final c in const [FlamePalette.deep, FlamePalette.mid, FlamePalette.hot, FlamePalette.core]) {
      f(c.r);
      f(c.g);
      f(c.b);
    }
    canvas.save();
    canvas.translate(r.left, r.top);
    canvas.drawRect(Offset.zero & r.size, Paint()..shader = shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShaderPainter old) => old.shader != shader || old.fire != fire || old.height != height || old.flat != flat || old.ratio != ratio;
}
