import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/ui.dart';
import '../domain/engine_rank.dart';
import 'engine_orb.dart';

/// A new Engine tier or level, waiting to be shown (set after a cardio session).
class PendingRankUp extends Notifier<(EngineRank, EngineRank)?> {
  @override
  (EngineRank, EngineRank)? build() => null;
  void set((EngineRank, EngineRank)? v) => state = v;
}

final pendingEngineRankUpProvider = NotifierProvider<PendingRankUp, (EngineRank, EngineRank)?>(PendingRankUp.new);

/// The Engine rank-up moment, distinct from the lifting one: the old orb is drawn into itself until it is one bright point, holds its breath,
/// and bursts into its new form, on the frame of the shockwave and the haptic; then its rings open, its gauge fills and its name rises.
/// 2.4 s. A tap goes to the end, and another one (or Continue) leaves. Reduce Motion: the new form and its name, at once.
class EngineRankUpScreen extends ConsumerStatefulWidget {
  const EngineRankUpScreen({super.key, this.onDone});

  /// What follows; null: back to where it was opened from.
  final VoidCallback? onDone;

  static const duration = Duration(milliseconds: 2400);

  /// Where in [duration] it bursts.
  static const burstsAt = 0.38;

  @override
  ConsumerState<EngineRankUpScreen> createState() => _EngineRankUpScreenState();
}

class _EngineRankUpScreenState extends ConsumerState<EngineRankUpScreen> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: EngineRankUpScreen.duration);
  late final Ticker _clock = createTicker((now) => _t.value = now.inMicroseconds / 4e6);
  final _t = ValueNotifier(0.25);
  ui.FragmentShader? _shader = EngineOrbPainter.newShader();
  var _started = false;

  @override
  void initState() {
    super.initState();
    if (_shader == null) {
      EngineOrbPainter.preload().then((_) {
        if (mounted) setState(() => _shader = EngineOrbPainter.newShader());
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
      _clock.start();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _clock.dispose();
    _t.dispose();
    _shader?.dispose();
    super.dispose();
  }

  void _tap() {
    if (_c.value > 0.7) {
      _done(context);
    } else {
      // Straight to the burst if it hasn't come yet, else to the end.
      _c.forward(from: _c.value < EngineRankUpScreen.burstsAt ? EngineRankUpScreen.burstsAt : 0.7);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pair = ref.watch(pendingEngineRankUpProvider);
    if (pair == null) {
      return Scaffold(body: Center(child: FilledButton(onPressed: () => context.pop(), child: const Text('Continue'))));
    }
    final (from, to) = pair;
    final tier = from.tier != to.tier;
    final color = engineColor(to.tier);
    const bursts = EngineRankUpScreen.burstsAt;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        key: const ValueKey('engine-rankup'),
        onTap: _tap,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final v = _c.value;
            final EngineOrbPainter orb;
            if (v < bursts) {
              // Drawn in, faster and faster, brighter and brighter; for the last beat only a trembling point is left.
              final k = (v / (bursts * 0.78)).clamp(0.0, 1.0), in_ = k * k * k;
              orb = _orb(from, scale: (1 - 0.93 * in_) * (1 + 0.05 * math.sin(v * 160) * k), glow: 1 + 1.4 * in_, rings: 1 - Curves.easeIn.transform(k), heat: from.heat * (1 - k), gauge: k < 1);
            } else {
              final k = (v - bursts) / (1 - bursts);
              final open = Motion.springSoft.transform((k * 1.9).clamp(0.0, 1.0));
              orb = _orb(
                to,
                scale: 0.07 + 0.93 * open,
                glow: 1 + 1.4 * (1 - Curves.easeOut.transform((k * 2.4).clamp(0.0, 1.0))),
                rings: Curves.easeOutBack.transform(((k - 0.12) / 0.4).clamp(0.0, 1.0)),
                heat: to.heat * Curves.easeInOut.transform(((k - 0.35) / 0.55).clamp(0.0, 1.0)),
                gauge: k > 0.2,
              );
            }
            final name = Curves.easeOutCubic.transform(((v - 0.6) / 0.18).clamp(0.0, 1.0));
            final button = Curves.easeOut.transform(((v - 0.7) / 0.14).clamp(0.0, 1.0));
            return SafeArea(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Spacer(),
                Burst(
                  trigger: v >= bursts && v < 1 ? true : null,
                  power: tier ? BurstPower.big : BurstPower.medium,
                  color: color,
                  radius: MediaQuery.sizeOf(context).width * (tier ? 0.62 : 0.5),
                  sparks: tier ? 60 : 26,
                  edge: 26,
                  onImpact: Haptics.milestone,
                  child: SizedBox.square(dimension: 300, child: CustomPaint(painter: orb)),
                ),
                const SizedBox(height: 24),
                Opacity(
                  opacity: name,
                  child: Transform.translate(
                    offset: Offset(0, 18 * (1 - name)),
                    child: Column(children: [
                      Text('ENGINE', style: AppType.label.copyWith(color: AppColors.textSecondary)),
                      Text(to.name, key: const ValueKey('rankup-name'), style: AppType.titleL.copyWith(fontSize: 40, color: color)),
                      if (tier) Text('A new form', style: TextStyle(color: AppColors.textSecondary)),
                    ]),
                  ),
                ),
                const Spacer(),
                Opacity(
                  opacity: button,
                  child: IgnorePointer(
                    ignoring: button < 0.5,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                      child: SizedBox(width: double.infinity, child: FilledButton(key: const ValueKey('rankup-continue'), onPressed: () => _done(context), child: const Text('Continue'))),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }

  EngineOrbPainter _orb(EngineRank r, {required double scale, required double glow, required double rings, required double heat, required bool gauge}) =>
      EngineOrbPainter(shader: _shader, tier: r.tier, level: r.level, heat: heat, t: () => _t.value, scale: scale.clamp(0.02, 1.4), glow: glow, rings: rings, gauge: gauge, repaint: _t);

  bool _left = false;
  void _done(BuildContext context) {
    if (_left) return;
    _left = true;
    if (widget.onDone case final next?) return next();
    ref.read(pendingEngineRankUpProvider.notifier).set(null);
    context.pop();
  }
}
