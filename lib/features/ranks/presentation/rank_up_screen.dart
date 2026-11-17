import 'dart:math' as math;
import '../../../core/haptics.dart';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/tilt.dart';
import '../../workout/data/finish_service.dart';
import '../domain/ranks.dart';
import 'rank_badge.dart';

/// Full-screen rank-up moment, in four beats: the old badge charges (it trembles and glows, with rising haptic ticks), a flash,
/// the new badge lands in a burst (the heavy haptic) and light sweeps over it, then the new rank name rises.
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
    // Rising ticks while the old badge charges, the heavy beat as the new one lands.
    void haptics() => Haptics.rankUp(lead: RankUpScreen.duration * RankUpScreen.landsAt);
    haptics();
    if (widget.loop) {
      _c.addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          Future<void>.delayed(const Duration(milliseconds: 900), () {
            if (!mounted) return;
            haptics();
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
    if (hero == null) return const Scaffold(backgroundColor: AppColors.background);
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
            final flash = from == null ? 0.0 : (1 - ((v - land) / 0.14).clamp(0.0, 1.0)) * (v >= land ? 1 : 0);
            final burst = ((v - land) / 0.36).clamp(0.0, 1.0);
            final shine = ((v - 0.46) / 0.3).clamp(0.0, 1.0);
            final title = Curves.easeOutCubic.transform(((v - 0.38) / 0.22).clamp(0.0, 1.0));
            final rest = Curves.easeOut.transform(((v - 0.55) / 0.25).clamp(0.0, 1.0));
            // The charge: a tremble that grows, on a badge that swells a little.
            final tremble = landed ? 0.0 : math.sin(v * RankUpScreen.duration.inMilliseconds / 1000 * 2 * math.pi * 16) * 5 * charge * charge;
            final fromColor = from == null ? color : tierColors[from.tier.index];
            return Stack(
              fit: StackFit.expand,
              children: [
                // The glow that builds under the old badge while it charges.
                if (!landed) CustomPaint(painter: _ChargePainter(progress: charge, color: fromColor)),
                CustomPaint(painter: _BurstPainter(progress: burst, color: color)),
                SafeArea(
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
                      if (!landed)
                        Transform.translate(
                          offset: Offset(tremble, 0),
                          child: Transform.scale(scale: 1 + 0.12 * Curves.easeIn.transform(charge), child: RankBadge(score: from, size: BadgeSize.hero, animate: false)),
                        )
                      else if (from == null)
                        Transform.translate(
                          offset: Offset(0, (1 - slam) * 420),
                          child: Transform.scale(scale: 0.4 + 0.6 * slam, child: RankBadge(score: hero.toScore, size: BadgeSize.hero)),
                        )
                      else
                        // Lands from a little too large, with one pass of light once it has settled.
                        Transform.scale(
                          scale: 1.5 - 0.5 * slam,
                          // The new badge can be turned in the light with a drag (a tap still continues).
                          child: Tilt(immediate: true, child: _Sheen(progress: shine, child: RankBadge(score: hero.toScore, size: BadgeSize.hero))),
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
                                style: const TextStyle(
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
                                style: const TextStyle(color: AppColors.textSecondary, fontSize: 16),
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
                                Text(o.name, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                              ]),
                          ],
                        ),
                      ),
                      const Spacer(flex: 3),
                      Opacity(
                        opacity: rest,
                        child: const Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: Text('Tap to continue', style: TextStyle(color: AppColors.textSecondary)),
                        ),
                      ),
                    ],
                  ),
                ),
                // The flash between the old rank and the new one.
                if (flash > 0) IgnorePointer(child: CustomPaint(painter: _FlashPainter(strength: flash, color: color))),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Expanding ring + light rays + sparks behind the badge.
class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final c = Offset(size.width / 2, size.height * 0.42);
    final fade = (1 - progress).clamp(0.0, 1.0);
    final maxR = size.width * 0.9;
    canvas.drawCircle(
      c,
      maxR * 0.55,
      Paint()
        ..shader = RadialGradient(colors: [color.withValues(alpha: 0.45 * (0.4 + 0.6 * fade)), color.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c, radius: maxR * 0.55)),
    );
    canvas.drawCircle(
      c,
      40 + maxR * Curves.easeOutCubic.transform(progress),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6 * fade + 1
        ..color = color.withValues(alpha: 0.8 * fade),
    );
    final rnd = math.Random(7);
    final spark = Paint()..color = Colors.white.withValues(alpha: fade);
    for (var i = 0; i < 28; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = 60 + (maxR * 0.6) * Curves.easeOut.transform(progress) * (0.5 + rnd.nextDouble() * 0.5);
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * d, 1.5 + rnd.nextDouble() * 2.5 * fade, spark);
    }
    final ray = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.35 * fade);
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8;
      final r0 = 90.0 + progress * 40, r1 = r0 + 60 * fade;
      canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * r0, c + Offset(math.cos(a), math.sin(a)) * r1, ray);
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.progress != progress || old.color != color;
}

/// The glow gathering behind the old badge while it charges.
class _ChargePainter extends CustomPainter {
  _ChargePainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.42);
    final r = size.width * (0.28 + 0.22 * progress);
    canvas.drawCircle(
      c,
      r,
      Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.5 * progress), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // Sparks drawn inward: energy gathering.
    final rnd = math.Random(11);
    final p = Paint()..color = AppColors.textPrimary.withValues(alpha: 0.7 * progress);
    for (var i = 0; i < 18; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final phase = (progress * 2 + rnd.nextDouble()) % 1;
      final d = size.width * 0.5 * (1 - phase) + 60;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * d, 1 + 1.5 * phase, p);
    }
  }

  @override
  bool shouldRepaint(covariant _ChargePainter old) => old.progress != progress || old.color != color;
}

/// A soft white flash from the badge outward, in the new tier's color at its edge.
class _FlashPainter extends CustomPainter {
  _FlashPainter({required this.strength, required this.color});
  final double strength;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.42);
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(0, 0.42 * 2 - 1),
          radius: 1.1,
          // Kept soft and short (a glow from the badge, not a white screen).
          colors: [AppColors.textPrimary.withValues(alpha: 0.55 * strength), color.withValues(alpha: 0.22 * strength), color.withValues(alpha: 0)],
          stops: const [0, 0.35, 0.8],
        ).createShader(Rect.fromCircle(center: c, radius: size.height * 0.6)),
    );
  }

  @override
  bool shouldRepaint(covariant _FlashPainter old) => old.strength != strength;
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
