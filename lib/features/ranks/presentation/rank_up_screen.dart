import 'dart:math' as math;
import '../../../core/haptics.dart';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/fit_text.dart';
import '../../../core/widgets/game_ui.dart';
import '../../workout/data/finish_service.dart';
import '../domain/ranks.dart';
import 'rank_badge.dart';

/// Full-screen rank-up moment, in five beats: the old badge charges (it trembles, glows and draws energy in, with rising haptic ticks),
/// collapses into a point of white light, the light swells into a star and holds its breath, then it bursts: the new badge lands on the frame
/// of the flash, the shockwave and the heavy haptic, in front of its turning rays, and its name rises. A new tier fills the screen with light
/// and shakes it; a new division is the same moment at half the strength. Nothing leaves by itself: Continue does (a tap during the show goes
/// to its end, a tap after it continues). Under Reduce Motion: the result at once.
class RankUpScreen extends StatefulWidget {
  const RankUpScreen({super.key, required this.changes, required this.onDone, this.loop = false, this.top});

  /// Only rank-ups (see [RankChange.isRankUp]); the best one is the hero.
  final List<RankChange> changes;

  /// Called once, by Continue.
  final VoidCallback onDone;

  /// Laid over the top of the screen once the show is over (Spotter and Skip after a workout).
  final Widget? top;

  /// Debug preview only: replay forever.
  final bool loop;

  static const duration = Duration(milliseconds: 2900);

  /// Where on the timeline the old badge starts to collapse, and where the new one lands (the flash, the burst and the heavy haptic).
  static const double collapsesAt = 0.22, landsAt = 0.46;

  @override
  State<RankUpScreen> createState() => _RankUpScreenState();
}

class _RankUpScreenState extends State<RankUpScreen> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: RankUpScreen.duration);

  /// The rays behind the new badge keep turning for as long as it is looked at.
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 40));
  bool _done = false, _started = false;

  late final RankChange? _hero = widget.changes.isEmpty ? null : _pickHero(widget.changes);

  static bool _newTier(RankChange c) => c.fromScore == null || c.fromScore!.tier != c.toScore.tier;

  static RankChange _pickHero(List<RankChange> changes) {
    // Prefer the overall rank, then a new tier, then the highest new rank.
    final overall = changes.where((c) => c.scope == RankChangeScope.overall);
    if (overall.isNotEmpty) return overall.first;
    final tiers = changes.where(_newTier);
    return (tiers.isEmpty ? changes : tiers).reduce((a, b) => b.toScore.value > a.toScore.value ? b : a);
  }

  @override
  void initState() {
    super.initState();
    _spin.value = 0;
    if (_hero == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
      return;
    }
    _c.addListener(_haptics);
    if (widget.loop) {
      _c.addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          Future<void>.delayed(const Duration(milliseconds: 1400), () {
            if (!mounted) return;
            _beat = 0;
            _c.forward(from: 0);
          });
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hero == null) return;
    if (reduceMotion(context)) {
      _beat = 9;
      _spin.stop();
      _c.value = 1;
    } else if (!_started) {
      _c.forward();
      _spin.repeat();
    }
    _started = true;
  }

  /// Rising ticks while the old badge charges and the light swells. (The heavy beat belongs to the burst: it is given on the frame of the impact.)
  int _beat = 0;
  void _haptics() {
    if (_beat > 4 || _done || _c.value < RankUpScreen.landsAt * _beat / 5) return;
    _beat < 3 ? Haptics.select() : Haptics.tap();
    _beat++;
  }

  void _tap() {
    if (_c.value >= 1) return _finish();
    final landed = _c.value >= RankUpScreen.landsAt;
    _beat = 9;
    _c.value = 1;
    if (!landed) Haptics.milestone();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hero = _hero;
    if (hero == null) return Scaffold(backgroundColor: AppColors.background);
    final color = tierColors[hero.toScore.tier.index];
    final others = widget.changes.where((c) => c != hero).toList();
    final from = hero.fromScore, tier = _newTier(hero);
    final size = MediaQuery.sizeOf(context), width = size.width;
    final badge = math.min(width * 0.6, size.height * 0.3);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final v = _c.value;
            const fold = RankUpScreen.collapsesAt, land = RankUpScreen.landsAt;
            double part(double a, double b) => ((v - a) / (b - a)).clamp(0.0, 1.0);
            final charge = from == null ? 1.0 : part(0, fold);
            final collapse = from == null ? 1.0 : Curves.easeInBack.transform(part(fold, fold + 0.09));
            // The light: it appears as the badge folds, swells, and draws a short breath right before it bursts.
            final swell = Curves.easeOutCubic.transform(part(fold + 0.03, land - 0.05)) * (1 - 0.35 * Curves.easeInOut.transform(part(land - 0.05, land)));
            final landed = v >= land;
            final slam = Curves.easeOutBack.transform(part(land, land + 0.15));
            final halo = landed ? Curves.easeOutCubic.transform(part(land, land + 0.18)) * (tier ? 0.42 : 0.26) : 0.0;
            final flash = landed ? math.pow(1 - part(land, land + 0.15), 1.7) * (tier ? 0.92 : 0.5) : 0.0;
            // A new tier shakes the screen: a few points, gone in 350 ms.
            final hit = part(land, land + 0.12);
            final shake = tier && landed && hit < 1 ? Offset(math.sin(hit * math.pi * 5) * 6, math.cos(hit * math.pi * 6) * 9) * (1 - hit) * (1 - hit) : Offset.zero;
            final shine = part(land + 0.2, land + 0.45);
            final title = Curves.easeOutCubic.transform(part(land + 0.1, land + 0.26));
            final rest = Curves.easeOut.transform(part(land + 0.3, land + 0.48));
            // The charge: a tremble that grows, on a badge that swells a little.
            final tremble = v < fold ? math.sin(v * RankUpScreen.duration.inMilliseconds / 1000 * 2 * math.pi * 16) * 6 * charge * charge : 0.0;
            final fromColor = from == null ? color : tierColors[from.tier.index];
            return Stack(
              fit: StackFit.expand,
              children: [
                Transform.translate(
                  offset: shake,
                  child: SafeArea(
                    child: Column(
                      children: [
                        const Spacer(flex: 5),
                        // The burst and the light come from the badge itself, wherever the layout puts it.
                        CustomPaint(
                          painter: landed
                              ? _HaloPainter(strength: halo, color: color, radius: width * 0.8, spin: _spin)
                              : _ChargePainter(progress: charge * (1 - part(fold, fold + 0.12)), color: fromColor, reach: width * 0.55),
                          foregroundPainter: landed ? null : _StarPainter(size: swell, turn: v, color: color, reach: width * (tier ? 0.62 : 0.42)),
                          child: Burst(
                            trigger: landed && v < 1 ? true : null,
                            power: tier ? BurstPower.big : BurstPower.medium,
                            radius: width * (tier ? 0.68 : 0.48),
                            sparks: tier ? 72 : 32,
                            color: color,
                            onImpact: Haptics.milestone,
                            child: landed
                                // Lands from too large, with one pass of light once it has settled. It can be turned in the light with a drag.
                                ? Transform.scale(
                                    scale: 1.7 - 0.7 * slam,
                                    child: Tilt(immediate: true, child: _Sheen(progress: shine, child: RankBadge(score: hero.toScore, size: BadgeSize.hero, width: badge))),
                                  )
                                : Transform.translate(
                                    offset: Offset(tremble, 0),
                                    child: Transform.scale(
                                      scale: math.max(0, (1 + 0.14 * Curves.easeIn.transform(charge)) * (1 - collapse)),
                                      child: RankBadge(score: from ?? hero.toScore, size: BadgeSize.hero, width: badge, animate: false),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 34),
                        Opacity(
                          opacity: title,
                          child: Transform.translate(
                            offset: Offset(0, (1 - title) * 30),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: Column(children: [
                                Text(tier ? 'NEW RANK' : 'RANK UP', style: TextStyle(fontFamily: 'Oxanium', fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 6, color: AppColors.textSecondary)),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    hero.toScore.label.toUpperCase(),
                                    style: TextStyle(
                                      fontFamily: 'Oxanium',
                                      fontSize: 50,
                                      height: 1.1,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.5,
                                      color: AppColors.ink(color),
                                      shadows: [Shadow(color: color.withValues(alpha: 0.55), blurRadius: 26)],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${hero.name}${hero.from == null ? '' : ' · from ${hero.from}'}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
                                ),
                              ]),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        // The lifts that went up as well.
                        Opacity(
                          opacity: rest,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            // They share the whole width, so their names have room.
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              for (final (i, o) in others.take(3).indexed) ...[
                                if (i > 0) SizedBox(width: others.length == 2 ? 28 : 12),
                                Flexible(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(maxWidth: others.length == 1 ? 260 : 160),
                                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                                      RankBadge(score: o.toScore, size: BadgeSize.small, width: 44, animate: false),
                                      const SizedBox(height: 6),
                                      FitText(o.name, maxLines: 2, minSize: 11, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.2, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                                    ]),
                                  ),
                                ),
                              ],
                            ]),
                          ),
                        ),
                        const Spacer(flex: 3),
                        // Its place is kept from the start.
                        IgnorePointer(
                          ignoring: rest < 0.5,
                          child: Opacity(
                            opacity: rest,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                              child: BigButton(key: const ValueKey('rank-up-continue'), label: "Let's go", icon: Icons.arrow_forward_rounded, onPressed: _finish),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (flash > 0) IgnorePointer(child: ColoredBox(color: Color.lerp(Colors.white, color, 0.12)!.withValues(alpha: flash.toDouble()))),
                if (widget.top != null && rest > 0) Positioned(top: 0, left: 0, right: 0, child: Opacity(opacity: rest, child: widget.top)),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Rays of light around [c], widening outwards and fading at [radius], turned by [turn] (radians).
void paintRays(Canvas canvas, Offset c, double radius, Color color, double turn, {int rays = 12}) {
  final path = Path();
  for (var i = 0; i < rays; i++) {
    final a = turn + i * 2 * math.pi / rays, half = math.pi / rays * (i.isEven ? 0.5 : 0.3);
    final far = radius * (i.isEven ? 1 : 0.82);
    path
      ..moveTo(c.dx, c.dy)
      ..lineTo(c.dx + math.cos(a - half) * far, c.dy + math.sin(a - half) * far)
      ..lineTo(c.dx + math.cos(a + half) * far, c.dy + math.sin(a + half) * far)
      ..close();
  }
  canvas.drawPath(
    path,
    Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: color.a * 0.6), color.withValues(alpha: 0)], stops: const [0, 0.5, 1]).createShader(Rect.fromCircle(center: c, radius: radius)),
  );
}

/// The badge turned into light: a white core with long thin spikes that turn slowly. [size] 0..1.
class _StarPainter extends CustomPainter {
  _StarPainter({required this.size, required this.turn, required this.color, required this.reach});
  final double size, turn, reach;
  final Color color;

  @override
  void paint(Canvas canvas, Size box) {
    if (size <= 0) return;
    final c = box.center(Offset.zero), white = Color.lerp(Colors.white, color, 0.06)!;
    // White spikes would vanish on a light page.
    final spike = ThemeData.estimateBrightnessForColor(AppColors.background) == Brightness.light ? Color.lerp(Colors.white, color, 0.7)! : white;
    final core = reach * 0.36 * size;
    canvas.drawCircle(
      c,
      core * 2.6,
      Paint()..shader = RadialGradient(colors: [white.withValues(alpha: 0.75), color.withValues(alpha: 0.35), color.withValues(alpha: 0)], stops: const [0, 0.42, 1]).createShader(Rect.fromCircle(center: c, radius: core * 2.6)),
    );
    final rnd = math.Random(3);
    for (var i = 0; i < 10; i++) {
      final a = i * 2 * math.pi / 10 + rnd.nextDouble() * 0.5 + turn * (i.isEven ? 1.6 : -1.1);
      final far = reach * size * (0.75 + 0.6 * rnd.nextDouble()), dir = Offset(math.cos(a), math.sin(a)), side = Offset(-dir.dy, dir.dx) * core * 0.13;
      final tip = c + dir * far;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx + side.dx, c.dy + side.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(c.dx - side.dx, c.dy - side.dy)
          ..close(),
        Paint()..shader = RadialGradient(colors: [spike, spike.withValues(alpha: 0.75), spike.withValues(alpha: 0)], stops: const [0, 0.5, 1]).createShader(Rect.fromCircle(center: c, radius: far)),
      );
    }
    canvas.drawCircle(c, core, Paint()..shader = RadialGradient(colors: [white, white, white.withValues(alpha: 0)], stops: const [0, 0.78, 1]).createShader(Rect.fromCircle(center: c, radius: core)));
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.size != size || old.turn != turn || old.color != color || old.reach != reach;
}

/// The new tier's light behind its badge, with its slowly turning rays.
class _HaloPainter extends CustomPainter {
  _HaloPainter({required this.strength, required this.color, required this.radius, required this.spin}) : super(repaint: spin);
  final Animation<double> spin;
  final double strength, radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..shader = RadialGradient(colors: [color.withValues(alpha: strength), color.withValues(alpha: strength * 0.35), color.withValues(alpha: 0)], stops: const [0, 0.45, 1])
            .createShader(Rect.fromCircle(center: c, radius: radius)),
    );
    paintRays(canvas, c, radius * (0.6 + strength), color.withValues(alpha: math.min(1, strength * 1.1)), spin.value * 2 * math.pi);
  }

  @override
  bool shouldRepaint(covariant _HaloPainter old) => old.strength != strength || old.color != color || old.radius != radius;
}

/// Energy gathering behind the old badge while it charges: its glow, and strokes of light pulled in from [reach], faster and faster.
class _ChargePainter extends CustomPainter {
  _ChargePainter({required this.progress, required this.color, required this.reach});
  final double progress, reach;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = reach * (0.56 + 0.44 * progress);
    canvas.drawCircle(
      c,
      r,
      Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.5 * progress), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final rnd = math.Random(11);
    final p = Paint()..strokeCap = StrokeCap.round;
    const n = 30;
    for (var i = 0; i < n; i++) {
      final a = (i + rnd.nextDouble()) * 2 * math.pi / n;
      final starts = rnd.nextDouble() * 0.62, wide = 1.2 + rnd.nextDouble() * 1.8, far = reach * (0.8 + rnd.nextDouble() * 0.5);
      final t = ((progress - starts) / 0.38).clamp(0.0, 1.0);
      if (t <= 0 || t >= 1) continue;
      final k = t * t; // it accelerates
      final d = far * (1 - k) + size.width * 0.2 * k, long = 8 + 46 * k * (1 - t * 0.5);
      final dir = Offset(math.cos(a), math.sin(a));
      p
        ..strokeWidth = wide
        ..color = Color.lerp(color, AppColors.textPrimary, 0.25 + 0.6 * k)!.withValues(alpha: math.min(1, t * 4) * 0.85);
      canvas.drawLine(c + dir * d, c + dir * (d + long), p);
    }
  }

  @override
  bool shouldRepaint(covariant _ChargePainter old) => old.progress != progress || old.color != color;
}

/// One pass of light across the landed badge (only where the badge is: the light is masked by its own shape).
class _Sheen extends StatelessWidget {
  const _Sheen({required this.progress, required this.child});
  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Always the same widget around the badge (the badge keeps its state); outside the sweep the light is simply off.
    final on = progress > 0 && progress < 1;
    final t = Curves.easeInOut.transform(progress);
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (rect) {
        final band = rect.width * 0.5;
        final x = -band + (rect.width + band * 2) * t;
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.textPrimary.withValues(alpha: 0), AppColors.textPrimary.withValues(alpha: on ? 0.4 : 0), AppColors.textPrimary.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(x - band / 2, 0, band, rect.height));
      },
      child: child,
    );
  }
}

/// Demo data for the debug preview.
List<RankChange> demoRankUps() => [
      RankChange(
        name: 'Overall',
        fromScore: RankScore.of(Tier.gold, division: 3, rr: 80),
        toScore: RankScore.of(Tier.platinum, division: 1, rr: 5),
        scope: RankChangeScope.overall,
      ),
      RankChange(
        name: 'Bench press',
        fromScore: RankScore.of(Tier.diamond, division: 3, rr: 90),
        toScore: RankScore.of(Tier.champion, division: 1, rr: 12),
        scope: RankChangeScope.exercise,
      ),
      RankChange(
        name: 'Chest',
        fromScore: RankScore.of(Tier.platinum, division: 2, rr: 70),
        toScore: RankScore.of(Tier.platinum, division: 3, rr: 3),
        scope: RankChangeScope.muscle,
      ),
    ];
