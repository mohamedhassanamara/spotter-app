import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../../companion/application/companion_controller.dart';
import '../../companion/rig/mascot_pose.dart';
import '../../companion/rig/mascot_view.dart';
import '../../ranks/presentation/rank_up_screen.dart' show paintRays;
import '../data/finish_service.dart';
import '../domain/after_workout.dart';

/// The first thing after a workout: a band of the theme's colour cuts across the screen, Spotter leaps out of it, and two words slam down,
/// each on its own haptic. 2.1 s, then [onDone]; a tap goes there at once. (Under Reduce Motion the summary does not show it.)
class FinishSplash extends ConsumerStatefulWidget {
  const FinishSplash({super.key, required this.headline, required this.line, this.record = false, required this.onDone});

  /// The splash of a finished workout.
  FinishSplash.workout(SessionSummary s, {super.key, required this.onDone})
      : headline = finishHeadline(s),
        line = '${s.workingSets} ${s.workingSets == 1 ? 'set' : 'sets'} in the bank',
        record = s.prs.isNotEmpty;

  /// The two words that slam down, and the quiet line under them.
  final (String, String) headline;
  final String line;

  /// Something was beaten: Spotter lifts the cup.
  final bool record;
  final VoidCallback onDone;

  static const duration = Duration(milliseconds: 2100);

  @override
  ConsumerState<FinishSplash> createState() => _FinishSplashState();
}

class _FinishSplashState extends ConsumerState<FinishSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: FinishSplash.duration);
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_finish);
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (top, bottom) = widget.headline;
    final companion = ref.watch(currentCompanionSettingsProvider);
    final size = MediaQuery.sizeOf(context);
    final art = math.min(size.width * 0.62, size.height * 0.34);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Semantics(
        button: true,
        label: '$top $bottom Tap to continue.',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('finish-splash'),
          behavior: HitTestBehavior.opaque,
          onTap: _finish,
          child: CustomPaint(
            painter: _BandPainter(_c, color: AppColors.primary, light: AppColors.textPrimary, dark: AppColors.background),
            child: SizedBox.expand(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                AnimatedBuilder(
                  animation: _c,
                  builder: (context, child) {
                    // Up out of the band, a little too far, then it keeps drifting up slowly.
                    final leap = Curves.easeOutBack.transform(((_c.value - 0.08) / 0.2).clamp(0.0, 1.0));
                    return Opacity(
                      opacity: ((_c.value - 0.08) / 0.05).clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset((1 - leap) * -size.width * 0.5, (1 - leap) * size.height * 0.3 - _c.value * 14),
                        child: Transform.rotate(angle: -0.5 * (1 - leap) - 0.08, child: Transform.scale(scale: 0.4 + 0.6 * leap + 0.05 * _c.value, child: child)),
                      ),
                    );
                  },
                  child: companion.enabled
                      ? MascotView(concept: companion.character, state: widget.record ? MascotState.pr : MascotState.hyped, size: art)
                      : Icon(widget.record ? Icons.emoji_events_rounded : Icons.fitness_center_rounded, size: art * 0.7, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 6),
                Transform.rotate(
                  angle: -0.05,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Strike(
                      delay: const Duration(milliseconds: 480),
                      from: 3,
                      sparks: 0,
                      radius: 1, // no ring: the second word brings it
                      onImpact: Haptics.success,
                      child: _Slab(top, width: size.width * 0.8),
                    ),
                    Strike(
                      delay: const Duration(milliseconds: 730),
                      from: 3,
                      radius: size.width * 0.5,
                      sparks: 40,
                      power: BurstPower.medium,
                      onImpact: Haptics.milestone,
                      child: _Slab(bottom, width: size.width * 0.86),
                    ),
                  ]),
                ),
                const SizedBox(height: 22),
                FadeUp(
                  delay: const Duration(milliseconds: 1050),
                  child: Text(
                    widget.line,
                    style: AppType.title.copyWith(color: AppColors.textPrimary),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Heavy letters with a thick edge, like a sticker: they read on the band and beside it, in dark and light themes.
class _Slab extends StatelessWidget {
  const _Slab(this.text, {required this.width});
  final String text;
  final double width;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontFamily: 'Oxanium', fontSize: 68, height: 1.02, fontWeight: FontWeight.w800, letterSpacing: 0.5);
    Paint edge(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: Stack(children: [
            Text(text, style: style.copyWith(foreground: edge(AppColors.textPrimary, 22))),
            Text(text, style: style.copyWith(foreground: edge(AppColors.background, 14))),
            Text(text, style: style.copyWith(color: AppColors.primary)),
          ]),
        ),
      ),
    );
  }
}

/// The diagonal band with its speed lines, light from below, and a few stars.
class _BandPainter extends CustomPainter {
  _BandPainter(this.t, {required this.color, required this.light, required this.dark}) : super(repaint: t);
  final Animation<double> t;
  final Color color, light, dark;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value, w = size.width, h = size.height;
    final sweep = Curves.easeOutCubic.transform((v / 0.16).clamp(0.0, 1.0));
    final shine = Curves.easeOut.transform(((v - 0.35) / 0.2).clamp(0.0, 1.0));
    paintRays(canvas, Offset(w / 2, h * 1.02), h * 0.75, color.withValues(alpha: 0.2 * shine), v * 0.5, rays: 16);

    canvas.save();
    canvas.translate(w / 2, h * 0.41);
    canvas.rotate(-0.52);
    final long = w * 2.4, half = h * 0.135;
    canvas.clipRect(Rect.fromLTRB(-long / 2, -half * 1.4, -long / 2 + long * sweep, half * 1.4));
    final body = Rect.fromLTRB(-long / 2, -half, long / 2, half);
    canvas.drawRect(body, Paint()..shader = LinearGradient(colors: [Color.lerp(color, dark, 0.72)!, Color.lerp(color, dark, 0.38)!]).createShader(body));
    // Speed lines run through it for as long as it is there.
    final rnd = math.Random(4);
    for (var i = 0; i < 16; i++) {
      final y = -half + (i + rnd.nextDouble()) * half * 2 / 16, len = w * (0.12 + 0.3 * rnd.nextDouble());
      final x = -long / 2 + ((rnd.nextDouble() + v * (0.9 + rnd.nextDouble())) % 1) * long;
      canvas.drawLine(Offset(x, y), Offset(x + len, y), Paint()..strokeCap = StrokeCap.round..strokeWidth = 2 + 3 * rnd.nextDouble()..color = Color.lerp(color, light, 0.3)!.withValues(alpha: 0.35));
    }
    final edge = Paint()..color = color;
    canvas.drawRect(Rect.fromLTRB(-long / 2, -half - 11, long / 2, -half), edge);
    canvas.drawRect(Rect.fromLTRB(-long / 2, half, long / 2, half + 11), edge);
    canvas.restore();

    for (final (i, (x, y, r)) in const [(0.12, 0.2, 13.0), (0.24, 0.13, 7.0), (0.9, 0.62, 11.0), (0.8, 0.12, 9.0), (0.08, 0.66, 8.0)].indexed) {
      final on = ((v - 0.3 - i * 0.04) / 0.1).clamp(0.0, 1.0);
      if (on > 0) _star(canvas, Offset(w * x, h * y), r * on * (0.8 + 0.2 * math.sin(v * 16 + i * 2)), Paint()..color = Color.lerp(color, light, 0.6)!);
    }
  }

  void _star(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 - math.pi / 2, d = i.isEven ? r : r * 0.3;
      final q = c + Offset(math.cos(a), math.sin(a)) * d;
      i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(path..close(), p);
  }

  @override
  bool shouldRepaint(_BandPainter old) => old.color != color || old.light != light || old.dark != dark;
}
