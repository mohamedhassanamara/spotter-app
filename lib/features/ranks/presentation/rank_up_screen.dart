import 'dart:math' as math;
import '../../../core/haptics.dart';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/burst.dart';
import '../../../core/ui/tilt.dart';
import '../../workout/data/finish_service.dart';
import '../domain/ranks.dart';
import 'rank_badge.dart';

/// Full-screen rank-up moment, in four beats: the old badge charges (it trembles, glows and draws energy in, with rising haptic ticks), the
/// new one lands on the frame of the shockwave, the flash and the heavy haptic, light sweeps over it, then the new rank name rises.
/// A new tier shakes the screen and leaves its light behind the badge; a new division is the same moment at half the strength.
/// A first placement has no old badge: the new one flies in. 2.6 s, tap anywhere to skip. Calls [onDone] once (on skip or at the end).
class RankUpScreen extends StatefulWidget {
  const RankUpScreen({super.key, required this.changes, required this.onDone, this.loop = false});

  /// Only rank-ups (see [RankChange.isRankUp]); the best one is the hero.
  final List<RankChange> changes;
  final VoidCallback onDone;

  /// Debug preview only: replay forever instead of finishing.
  final bool loop;

  static const duration = Duration(milliseconds: 2600);

  /// Where on the timeline the new badge lands (the flash, the burst and the heavy haptic).
  static const double landsAt = 0.24;

  @override
  State<RankUpScreen> createState() => _RankUpScreenState();
}

class _RankUpScreenState extends State<RankUpScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: RankUpScreen.duration);
  bool _done = false;

  late final RankChange? _hero = widget.changes.isEmpty ? null : _pickHero(widget.changes);

  static RankChange _pickHero(List<RankChange> changes) {
    // Prefer the overall rank, then the highest new rank.
    final overall = changes.where((c) => c.scope == RankChangeScope.overall);
    if (overall.isNotEmpty) return overall.first;
    return changes.reduce((a, b) => b.toScore.value > a.toScore.value ? b : a);
  }

  @override
  void initState() {
    super.initState();
    if (_hero == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
      return;
    }
    _c.addListener(_haptics);
    if (widget.loop) {
      _c.addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          Future<void>.delayed(const Duration(milliseconds: 900), () {
            if (!mounted) return;
            _beat = 0;
            _c.forward(from: 0);
          });
        }
      });
      _c.forward();
    } else {
      _c.forward().whenComplete(_finish);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduce Motion: the result, without the show (a tap still continues).
    if ((MediaQuery.maybeDisableAnimationsOf(context) ?? false) && _hero != null && _c.isAnimating) {
      _c.stop();
      _c.value = 1;
    }
  }

  /// Rising ticks while the old badge charges. (The heavy beat belongs to the burst: it is given on the frame of the impact.)
  int _beat = 0;
  void _haptics() {
    if (_beat > 2 || _done || _c.value < RankUpScreen.landsAt * _beat / 3) return;
    _beat < 2 ? Haptics.select() : Haptics.tap();
    _beat++;
  }

  void _finish() {
    if (_done) return;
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
    final hero = _hero;
    if (hero == null) return Scaffold(backgroundColor: AppColors.background);
    final color = tierColors[hero.toScore.tier.index];
    final others = widget.changes.where((c) => c != hero).toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final v = _c.value;
            // Timeline (fraction of 2.6 s). Under Reduce Motion it is shown at its end.
            const land = RankUpScreen.landsAt;
            final from = hero.fromScore;
            final charge = from == null ? 1.0 : (v / land).clamp(0.0, 1.0); // the old badge winds up
            final landed = v >= land || from == null;
            final slam = from == null
                ? Curves.easeOutBack.transform((v / 0.3).clamp(0.0, 1.0)) // a first placement flies in
                : Curves.easeOutBack.transform(((v - land) / 0.2).clamp(0.0, 1.0));
            final tier = from == null || from.tier != hero.toScore.tier;
            final width = MediaQuery.sizeOf(context).width;
            // The light the new badge keeps behind it once it has landed.
            final halo = v < land ? 0.0 : Curves.easeOutCubic.transform(((v - land) / 0.2).clamp(0.0, 1.0)) * (tier ? 0.42 : 0.24);
            // A new tier shakes the screen: a few points, gone in 300 ms.
            final hit = ((v - land) / 0.12).clamp(0.0, 1.0);
            final shake = tier && v >= land && hit < 1 ? Offset(math.sin(hit * math.pi * 5) * 5, math.cos(hit * math.pi * 6) * 7) * (1 - hit) * (1 - hit) : Offset.zero;
            final shine = ((v - 0.46) / 0.3).clamp(0.0, 1.0);
            final title = Curves.easeOutCubic.transform(((v - 0.38) / 0.22).clamp(0.0, 1.0));
            final rest = Curves.easeOut.transform(((v - 0.55) / 0.25).clamp(0.0, 1.0));
            // The charge: a tremble that grows, on a badge that swells a little.
            final tremble = landed ? 0.0 : math.sin(v * RankUpScreen.duration.inMilliseconds / 1000 * 2 * math.pi * 16) * 5 * charge * charge;
            final fromColor = from == null ? color : tierColors[from.tier.index];
            return Stack(
              fit: StackFit.expand,
              children: [
                Transform.translate(
                  offset: shake,
                  child: SafeArea(
                  child: Column(
                    children: [
                      const Spacer(flex: 2),
                      Opacity(
                        opacity: title,
                        child: Text(
                          'RANK UP',
                          style: TextStyle(
                            fontFamily: 'Oxanium',
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 6,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // The burst and the light come from the badge itself, wherever the layout puts it.
                      CustomPaint(
                        painter: landed ? _HaloPainter(strength: halo, color: color, radius: width * 0.72) : _ChargePainter(progress: charge, color: fromColor, reach: width * 0.5),
                        child: Burst(
                          trigger: v >= land && v < 1 ? true : null,
                          power: tier ? BurstPower.big : BurstPower.medium,
                          radius: width * (tier ? 0.62 : 0.44),
                          sparks: tier ? 64 : 26,
                          color: color,
                          onImpact: Haptics.milestone,
                          child: !landed
                              ? Transform.translate(
                                  offset: Offset(tremble, 0),
                                  child: Transform.scale(scale: 1 + 0.12 * Curves.easeIn.transform(charge), child: RankBadge(score: from, size: BadgeSize.hero, animate: false)),
                                )
                              : from == null
                                  ? Transform.translate(
                                      offset: Offset(0, (1 - slam) * 420),
                                      child: Transform.scale(scale: 0.4 + 0.6 * slam, child: RankBadge(score: hero.toScore, size: BadgeSize.hero)),
                                    )
                                  // Lands from a little too large, with one pass of light once it has settled.
                                  : Transform.scale(
                                      scale: 1.5 - 0.5 * slam,
                                      // The new badge can be turned in the light with a drag (a tap still continues).
                                      child: Tilt(immediate: true, child: _Sheen(progress: shine, child: RankBadge(score: hero.toScore, size: BadgeSize.hero))),
                                    ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Opacity(
                        opacity: title,
                        child: Transform.translate(
                          offset: Offset(0, (1 - title) * 24),
                          child: Column(
                            children: [
                              Text(
                                hero.toScore.label.toUpperCase(),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Oxanium',
                                  fontSize: 36,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${hero.name}${hero.from == null ? '' : ' · from ${hero.from}'}',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Opacity(
                        opacity: rest,
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 14,
                          runSpacing: 10,
                          children: [
                            for (final o in others.take(6))
                              Column(mainAxisSize: MainAxisSize.min, children: [
                                RankBadge(score: o.toScore, size: BadgeSize.small, width: 40, animate: false),
                                const SizedBox(height: 4),
                                Text(o.name, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                              ]),
                          ],
                        ),
                      ),
                      const Spacer(flex: 3),
                      Opacity(
                        opacity: rest,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: Text('Tap to continue', style: TextStyle(color: AppColors.textSecondary)),
                        ),
                      ),
                    ],
                  ),
                ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The new tier's light behind its badge.
class _HaloPainter extends CustomPainter {
  _HaloPainter({required this.strength, required this.color, required this.radius});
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
