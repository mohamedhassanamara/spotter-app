import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../../../../core/theme/flame_palette.dart';
import 'flame.dart';

/// C · Google's animated Noto fire emoji (CC BY 4.0, LICENSES.md), recolored to the app's flame tones. The file itself is a loop of just
/// over a second; it is played at a pace that keeps changing, while the whole flame leans and stretches with noise, so two rounds are
/// never the same. Its shapes do come back, though: that is the limit of a finished file.
class LottieFlame extends StatefulWidget {
  const LottieFlame({super.key, required this.fire});
  final FlameController fire;

  static const file = 'assets/animations/noto_fire.json';

  @override
  State<LottieFlame> createState() => _LottieFlameState();
}

class _LottieFlameState extends State<LottieFlame> {
  LottieDrawable? _flame;

  @override
  void initState() {
    super.initState();
    AssetLottie(LottieFlame.file).load().then((c) {
      if (mounted) setState(() => _flame = LottieDrawable(c));
    });
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.infinite, painter: _flame == null ? null : _LottiePainter(_flame!, widget.fire));
}

class _LottiePainter extends CustomPainter {
  _LottiePainter(this.flame, this.fire) : super(repaint: fire);
  final LottieDrawable flame;
  final FlameController fire;

  @override
  void paint(Canvas canvas, Size size) {
    final up = fire.ignite;
    if (up <= 0) return;
    final t = fire.time;
    final glow = fire.glow.clamp(0.0, 1.3), centre = Offset(size.width / 2, size.height * 0.56), r = size.height * 0.62;
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..shader = RadialGradient(colors: [FlamePalette.mid.withValues(alpha: 0.32 * glow), FlamePalette.mid.withValues(alpha: 0.10 * glow), FlamePalette.mid.withValues(alpha: 0)], stops: const [0, 0.5, 1])
            .createShader(Rect.fromCircle(center: centre, radius: r)),
    );
    // Its own pace: between two thirds and one and a third of the original.
    final played = t * 0.82 + 0.9 * math.sin(t * 0.31) + 0.35 * math.sin(t * 0.83 + 1);
    flame.setProgress((played / 1.083) % 1);
    final side = size.height * 0.98;
    canvas.save();
    canvas.translate(size.width / 2, size.height * 0.97);
    canvas.skew((noise1(t * 0.8) - 0.5) * 0.22, 0);
    canvas.scale((0.7 + 0.3 * up) * (1 + 0.05 * fire.flare), up * (1 + 0.14 * fire.flare) * (0.97 + 0.07 * noise1(t * 1.1 + 20)));
    flame.draw(canvas, Rect.fromLTWH(-side / 2, -side, side, side));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LottiePainter old) => old.flame != flame || old.fire != fire;
}
