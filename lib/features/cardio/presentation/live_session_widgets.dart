import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/ui/ui.dart';
import '../domain/live_status.dart';
import '../domain/plan_models.dart';
import '../domain/session_text.dart';
import '../domain/zones.dart';
import '../domain/live_hr.dart';

/// Color of a heart-rate zone (1–5): grey, mint, yellow, orange, red.
Color zoneColor(int zone) => AppColors.zone(zone);

String mmss(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// The heart rate, huge, colored by its zone, with the zone name and the age of the reading ("HR · 4 s ago"). A stale reading is greyed out
/// (and a missing one is "--"). The number counts between values and its color fades between zones.
class HrHero extends StatelessWidget {
  const HrHero({super.key, required this.bpm, required this.lastBpm, required this.zone, required this.stale, required this.age, this.big = false, this.onLongPress});

  /// The fresh reading (null when stale or none), and the last one seen (shown greyed when stale).
  final double? bpm;
  final double? lastBpm;
  final int? zone;
  final bool stale;
  final Duration? age;
  final bool big;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shown = bpm ?? lastBpm;
    final color = stale || zone == null ? t.textTertiary : zoneColor(zone!);
    final size = big ? 150.0 : 100.0;
    final ageText = age == null ? 'HR · waiting for Health' : 'HR · ${age!.inSeconds} s ago';
    return Pressable(
      onLongPress: onLongPress,
      scale: 1,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedDefaultTextStyle(
          duration: motion(context, Motion.medium),
          curve: Motion.enter,
          style: AppType.displayXL.copyWith(fontSize: size, height: 1, color: color),
          child: shown == null
              ? const Text('--', key: ValueKey('live-hr'))
              : reduceMotion(context)
                  ? Text('${shown.round()}', key: const ValueKey('live-hr'))
                  : TweenAnimationBuilder<double>(
                      tween: Tween(end: shown),
                      duration: Motion.medium,
                      curve: Motion.enter,
                      builder: (_, v, _) => Text('${v.round()}', key: const ValueKey('live-hr')),
                    ),
        ),
        const SizedBox(height: 2),
        AnimatedDefaultTextStyle(
          duration: motion(context, Motion.medium),
          style: AppType.title.copyWith(fontSize: big ? 24 : 19, color: color),
          child: Text(
            stale || zone == null ? 'No fresh heart rate' : '${zoneWord(zone!)} · Zone $zone',
            key: const ValueKey('live-zone-name'),
          ),
        ),
        const SizedBox(height: 2),
        Text(ageText, key: const ValueKey('live-hr-age'), style: AppType.caption.copyWith(color: stale ? AppColors.warning : t.textSecondary, fontSize: big ? 15 : 13)),
      ]),
    );
  }
}

/// A horizontal bar of the five zones with their bpm boundaries, the target range highlighted, and a marker for the heart rate right now
/// that glides along the bar.
class ZoneGauge extends StatelessWidget {
  const ZoneGauge({super.key, required this.zones, required this.targetZone, required this.bpm});
  final HrZones zones;

  /// The step's target zone (null for steps judged by effort: nothing highlighted).
  final int? targetZone;

  /// Null when there is no fresh reading: no marker.
  final double? bpm;

  static const double _side = 14;
  static const double _bar = 18;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final lo = zones.zone(1).low.toDouble() - 8;
    final hi = zones.zone(5).high.toDouble() + 4;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth - 2 * _side;
      double x(num v) => _side + (v - lo) / (hi - lo) * w;
      final marker = bpm == null ? null : x(bpm!.clamp(lo, hi));
      final tz = targetZone;
      return SizedBox(
        key: const ValueKey('live-gauge'),
        height: 72,
        child: Stack(clipBehavior: Clip.none, children: [
          // The zones.
          for (var z = 1; z <= 5; z++)
            Positioned(
              left: x(z == 1 ? lo : zones.zone(z).low) + (z == 1 ? 0 : 1),
              width: x(zones.zone(z).high) - x(z == 1 ? lo : zones.zone(z).low) - (z == 1 ? 1 : 2),
              top: 26,
              height: _bar,
              child: AnimatedContainer(
                duration: motion(context, Motion.medium),
                decoration: BoxDecoration(
                  color: zoneColor(z).withValues(alpha: tz == null ? 0.4 : (z == tz ? 1 : 0.28)),
                  borderRadius: BorderRadius.horizontal(left: Radius.circular(z == 1 ? 9 : 3), right: Radius.circular(z == 5 ? 9 : 3)),
                ),
              ),
            ),
          // The target range: a bracket above it.
          if (tz != null)
            Positioned(
              left: x(tz == 1 ? lo : zones.zone(tz).low),
              width: x(zones.zone(tz).high) - x(tz == 1 ? lo : zones.zone(tz).low),
              top: 18,
              height: 32,
              child: IgnorePointer(
                child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: t.text, width: 1.5), borderRadius: BorderRadius.circular(8))),
              ),
            ),
          // The boundaries in bpm.
          for (final b in [for (var z = 1; z <= 5; z++) zones.zone(z).low, zones.zone(5).high])
            Positioned(
              left: x(b) - 20,
              width: 40,
              top: 54,
              child: Text('$b', textAlign: TextAlign.center, style: AppType.caption.copyWith(color: t.textSecondary, fontSize: 11, fontFeatures: AppType.tabular)),
            ),
          // Where the heart rate is now.
          AnimatedPositioned(
            duration: motion(context, Motion.slow),
            curve: Motion.enter,
            left: (marker ?? _side) - 8,
            top: 6,
            width: 16,
            height: 30,
            child: AnimatedOpacity(
              duration: motion(context, Motion.medium),
              opacity: marker == null ? 0 : 1,
              child: Column(children: [
                Container(width: 16, height: 16, decoration: BoxDecoration(color: t.text, shape: BoxShape.circle, border: Border.all(color: t.background, width: 3))),
                Container(width: 3, height: 14, color: t.text),
              ]),
            ),
          ),
        ]),
      );
    });
  }
}

/// The current step as a ring: name above, a big countdown inside, the ring fills as the step goes.
class StepRing extends StatelessWidget {
  const StepRing({super.key, required this.name, required this.stepIndex, required this.secondsLeft, required this.fraction, required this.color, this.big = false, this.checkOverlay});
  final String name;
  final int stepIndex;
  final int secondsLeft;
  final double fraction;
  final Color color;
  final bool big;

  /// The checkmark that bursts out when a step ends.
  final Widget? checkOverlay;

  @override
  Widget build(BuildContext context) {
    final size = big ? 236.0 : 176.0;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      // A step change: the new name fades and slides in (a new widget per step, so there is never a second name on screen).
      () {
        final text = Text(name, key: const ValueKey('live-step-name'), textAlign: TextAlign.center, style: AppType.titleL.copyWith(fontSize: big ? 34 : 26));
        return reduceMotion(context)
            ? text
            : text.animate(key: ValueKey(stepIndex)).fadeIn(duration: Motion.medium, curve: Motion.enter).moveY(begin: 12, end: 0, duration: Motion.medium, curve: Motion.enter);
      }(),
      const SizedBox(height: 8),
      Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        SRing(value: fraction, size: size, stroke: big ? 15 : 12, color: color, track: context.tokens.raised, animate: false, child: Text(mmss(secondsLeft), key: const ValueKey('live-step-timer'), style: AppType.displayXL.copyWith(fontSize: big ? 66 : 48))),
        ?checkOverlay,
      ]),
    ]);
  }
}

/// Every step of the session as a segment (width = its length): done, current (filling), upcoming.
class StepTimeline extends StatelessWidget {
  const StepTimeline({super.key, required this.steps, required this.currentIndex, required this.fraction});
  final List<SessionStep> steps;
  final int currentIndex;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      key: const ValueKey('live-progress'),
      height: 10,
      child: Row(children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            flex: steps[i].seconds,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Stack(children: [
                Positioned.fill(child: ColoredBox(color: i < currentIndex ? t.mint : t.raised)),
                if (i == currentIndex)
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fraction.clamp(0.0, 1.0),
                      child: ColoredBox(color: t.mint),
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Elapsed time, % of the time in the target zone so far, average heart rate.
class LiveStatsRow extends StatelessWidget {
  const LiveStatsRow({super.key, required this.elapsed, required this.inZonePct, required this.avgHr});
  final int elapsed;
  final double? inZonePct;
  final double? avgHr;

  @override
  Widget build(BuildContext context) {
    Widget tile(String key, String label, String value) => Expanded(
          child: Column(children: [
            Text(value, key: ValueKey(key), style: AppType.number.copyWith(fontSize: 26)),
            Text(label, style: AppType.caption.copyWith(color: context.tokens.textSecondary)),
          ]),
        );
    return SCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        tile('live-elapsed', 'elapsed', mmss(elapsed)),
        tile('live-inzone', 'in zone', inZonePct == null ? '--' : '${inZonePct!.round()}%'),
        tile('live-avg-hr', 'avg HR', avgHr == null ? '--' : '${avgHr!.round()}'),
      ]),
    );
  }
}

/// Color of the status line.
Color hintColor(LiveHint h) => switch (h) {
      LiveHint.inZone => AppColors.primary,
      LiveHint.easeOff || LiveHint.walkUntil => AppColors.danger,
      LiveHint.pickUp => AppColors.warning,
      LiveHint.byFeel || LiveHint.effort => AppColors.textSecondary,
    };

/// The debug overlay: how long samples take to get from the Watch into Health and to the app.
class HrDebugOverlay extends StatelessWidget {
  const HrDebugOverlay({super.key, required this.count, required this.lastDelay, required this.stats});
  final int count;
  final Duration? lastDelay;
  final HrDelayStats? stats;

  @override
  Widget build(BuildContext context) {
    String s(Duration? d) => d == null ? '--' : '${(d.inMilliseconds / 1000).toStringAsFixed(1)} s';
    return Container(
      key: const ValueKey('live-hr-debug'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(10)),
      child: Text(
        'Health sync delay · $count samples\nlast ${s(lastDelay)} · min ${s(stats?.min)} · median ${s(stats?.median)} · max ${s(stats?.max)}',
        style: AppType.caption.copyWith(color: AppColors.textPrimary, fontSize: 11, fontFeatures: AppType.tabular),
      ),
    );
  }
}
