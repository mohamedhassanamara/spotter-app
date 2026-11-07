import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/engine_rank.dart';
import 'engine_orb.dart';

/// A new Engine tier or level, waiting to be shown (set after a cardio session).
class PendingRankUp extends Notifier<(EngineRank, EngineRank)?> {
  @override
  (EngineRank, EngineRank)? build() => null;
  void set((EngineRank, EngineRank)? v) => state = v;
}

final pendingEngineRankUpProvider = NotifierProvider<PendingRankUp, (EngineRank, EngineRank)?>(PendingRankUp.new);

/// The Engine rank-up moment, distinct from the lifting one: the screen darkens, the orb collapses into a bright point, a beat of
/// stillness with a haptic, then it bursts into its new form with a shockwave ring and the name appears. Reduce Motion: the new form
/// and name, calmly.
class EngineRankUpScreen extends ConsumerStatefulWidget {
  const EngineRankUpScreen({super.key});

  @override
  ConsumerState<EngineRankUpScreen> createState() => _EngineRankUpScreenState();
}

class _EngineRankUpScreenState extends ConsumerState<EngineRankUpScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  var _haptic = false;
  var _started = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pair = ref.watch(pendingEngineRankUpProvider);
    if (pair == null) {
      return Scaffold(body: Center(child: FilledButton(onPressed: () => context.pop(), child: const Text('Continue'))));
    }
    final (from, to) = pair;
    final still = MediaQuery.of(context).disableAnimations;
    if (!_started) {
      _started = true;
      if (still) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        key: const ValueKey('engine-rankup'),
        onTap: () {
          if (_c.value >= 0.85) _done(context);
        },
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final v = _c.value;
            if (!_haptic && v >= 0.42 && !still) {
              _haptic = true;
              HapticFeedback.heavyImpact();
            }
            Widget orb;
            if (v < 0.30) {
              // Collapse: the old form shrinks to a point and brightens.
              final k = Curves.easeIn.transform(v / 0.30);
              orb = _paint(from, scale: 1 - 0.96 * k, glow: 1 + k, gauge: false);
            } else if (v < 0.5) {
              // Stillness: one bright point.
              final pulse = 1 + 0.15 * math.sin((v - 0.3) * 40);
              orb = _paint(EngineRank(tier: EngineTier.spark, level: null, heat: 0, position: 0), scale: 0.22 * pulse, glow: 2, gauge: false, white: true);
            } else {
              final k = ((v - 0.5) / 0.5).clamp(0.0, 1.0);
              orb = _paint(to, scale: Curves.easeOutBack.transform(math.min(1.0, k * 1.6)), glow: 1.2, gauge: true, shock: k < 0.7 ? k / 0.7 : -1);
            }
            final nameOpacity = ((v - 0.72) / 0.2).clamp(0.0, 1.0);
            return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Spacer(),
              orb,
              const SizedBox(height: 24),
              Opacity(
                opacity: nameOpacity,
                child: Column(children: [
                  Text('ENGINE', style: AppType.label.copyWith(color: AppColors.textSecondary)),
                  Text(to.name, key: const ValueKey('rankup-name'), style: AppType.titleL.copyWith(fontSize: 40, color: engineColor(to.tier))),
                  if (from.tier != to.tier) const Text('A new form', style: TextStyle(color: AppColors.textSecondary)),
                ]),
              ),
              const Spacer(),
              Opacity(
                opacity: nameOpacity,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: SizedBox(width: double.infinity, child: FilledButton(key: const ValueKey('rankup-continue'), onPressed: () => _done(context), child: const Text('Continue'))),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _paint(EngineRank r, {required double scale, required double glow, required bool gauge, double shock = -1, bool white = false}) {
    return SizedBox(
      width: 300,
      height: 300,
      child: CustomPaint(
        painter: white
            ? _PointPainter(scale)
            : EngineOrbPainter(tier: r.tier, level: r.level, heat: r.heat, t: 0.25, scale: scale.clamp(0.02, 1.4), glow: glow, shock: shock, gauge: gauge),
      ),
    );
  }

  void _done(BuildContext context) {
    ref.read(pendingEngineRankUpProvider.notifier).set(null);
    context.pop();
  }
}

class _PointPainter extends CustomPainter {
  _PointPainter(this.scale);
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(c, 60 * scale, Paint()..color = Colors.white.withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    canvas.drawCircle(c, 10 * scale + 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_PointPainter old) => old.scale != scale;
}
