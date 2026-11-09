import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/ui/ui.dart';
import '../domain/live_status.dart';
import '../domain/plan_models.dart';
import '../domain/session_text.dart';
import '../domain/zones.dart';
import '../domain/live_hr.dart';
import 'live_layout.dart';

/// Color of a heart-rate zone (1–5): grey, mint, yellow, orange, red.
Color zoneColor(int zone) => AppColors.zone(zone);

String mmss(int s) =>
    '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// A box of exactly [height] whose content can never overflow it (a Column inside may be taller for a few frames while a size animates).
class FixedHeight extends StatelessWidget {
  const FixedHeight({
    super.key,
    required this.height,
    required this.child,
    this.alignment = Alignment.center,
  });
  final double height;
  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height < 0 ? 0 : height,
    child: ClipRect(
      child: OverflowBox(
        minHeight: 0,
        maxHeight: double.infinity,
        alignment: alignment,
        child: child,
      ),
    ),
  );
}

/// The heart rate, huge, colored by its zone, with the zone name and the age of the reading ("Easy · Zone 2 · 4 s ago"). A stale reading is greyed
/// out. The number counts between values and its color fades between zones. [fontSize] comes from the layout (it shrinks on small screens).
class HrHero extends StatelessWidget {
  const HrHero({
    super.key,
    required this.bpm,
    required this.lastBpm,
    required this.zone,
    required this.stale,
    required this.age,
    required this.fontSize,
    this.big = false,
    this.onLongPress,
  });

  /// The fresh reading (null when stale or none), and the last one seen (shown greyed when stale).
  final double? bpm;
  final double? lastBpm;
  final int? zone;
  final bool stale;
  final Duration? age;
  final double fontSize;
  final bool big;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shown = bpm ?? lastBpm;
    final color = stale || zone == null ? t.textTertiary : zoneColor(zone!);
    final ageText = age == null
        ? 'waiting for Health'
        : '${age!.inSeconds} s ago';
    final zoneText = stale || zone == null
        ? 'No fresh heart rate'
        : '${zoneWord(zone!)} · Zone $zone';
    final lineSize = big ? 20.0 : 17.0;
    Widget number(Color c) {
      final style = AppType.displayXL.copyWith(
        fontSize: fontSize,
        height: 1,
        color: c,
      );
      if (shown == null) {
        return Text('--', key: const ValueKey('live-hr'), style: style);
      }
      if (reduceMotion(context)) {
        return Text(
          '${shown.round()}',
          key: const ValueKey('live-hr'),
          style: style,
        );
      }
      return TweenAnimationBuilder<double>(
        tween: Tween(end: shown),
        duration: Motion.medium,
        curve: Motion.enter,
        builder: (_, v, _) =>
            Text('${v.round()}', key: const ValueKey('live-hr'), style: style),
      );
    }

    return Pressable(
      onLongPress: onLongPress,
      scale: 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: fontSize,
            child: OverflowBox(
              minHeight: 0,
              maxHeight: double.infinity,
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: color),
                duration: motion(context, Motion.medium),
                builder: (_, c, _) => number(c ?? color),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 22,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    zoneText,
                    key: const ValueKey('live-zone-name'),
                    style: AppType.title.copyWith(
                      fontSize: lineSize,
                      color: color,
                    ),
                  ),
                  Text(
                    '  ·  ',
                    style: AppType.caption.copyWith(
                      color: t.textTertiary,
                      fontSize: lineSize - 4,
                    ),
                  ),
                  Text(
                    'HR · $ageText',
                    key: const ValueKey('live-hr-age'),
                    style: AppType.caption.copyWith(
                      color: stale ? AppColors.warning : t.textSecondary,
                      fontSize: lineSize - 4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// No heart rate yet: one quiet line instead of a big empty number, so the timer gets the room. No box, no grey block.
class HrWaitingRow extends StatelessWidget {
  const HrWaitingRow({super.key, this.noWorkoutHint = false});

  /// A minute went by without a sample: the line is also the hint (`live-hr-hint`).
  final bool noWorkoutHint;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      key: const ValueKey('live-hr-compact'),
      height: LiveMetrics.waitingHeight,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.favorite_rounded, size: 16, color: t.textSecondary),
              const SizedBox(width: 8),
              Text(
                'Waiting for heart rate · start a workout on your Watch',
                key: noWorkoutHint ? const ValueKey('live-hr-hint') : null,
                style: AppType.bodyS.copyWith(color: t.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A horizontal bar of the five zones with their bpm boundaries, the target range outlined in mint, and a pointer with the value above it for the
/// heart rate right now that glides along the bar. The numbers sit exactly under the segment edges (the segments start and end on the zone
/// boundaries; the thin gaps between them are centered on the boundary).
class ZoneGauge extends StatelessWidget {
  const ZoneGauge({
    super.key,
    required this.zones,
    required this.targetZone,
    required this.bpm,
  });
  final HrZones zones;

  /// The step's target zone (null for steps judged by effort: nothing outlined).
  final int? targetZone;

  /// Null when there is no fresh reading: no pointer.
  final double? bpm;

  static const double height = LiveMetrics.gaugeHeight;
  static const double _side = 22; // room for half of the first and last number
  static const double _bar = 14;
  static const double _barTop = 28;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bounds = [
      for (var z = 1; z <= 5; z++) zones.zone(z).low,
      zones.zone(5).high,
    ];
    final lo = bounds.first.toDouble();
    final hi = bounds.last.toDouble();
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth - 2 * _side;
        double x(num v) => _side + (v - lo) / (hi - lo) * w;
        final marker = bpm == null ? null : x(bpm!.clamp(lo, hi));
        final tz = targetZone;
        return SizedBox(
          key: const ValueKey('live-gauge'),
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // The zones: edge to edge, a thin gap centered on each boundary.
              for (var z = 1; z <= 5; z++)
                Positioned(
                  left: x(bounds[z - 1]) + (z == 1 ? 0 : 1),
                  width:
                      x(bounds[z]) -
                      x(bounds[z - 1]) -
                      (z == 1 || z == 5 ? 1 : 2),
                  top: _barTop,
                  height: _bar,
                  child: AnimatedContainer(
                    duration: motion(context, Motion.medium),
                    decoration: BoxDecoration(
                      color: AppColors.gaugeZones[z - 1].withValues(
                        alpha: tz == null ? 0.7 : (z == tz ? 1 : 0.32),
                      ),
                      borderRadius: BorderRadius.horizontal(
                        left: Radius.circular(z == 1 ? 7 : 2),
                        right: Radius.circular(z == 5 ? 7 : 2),
                      ),
                    ),
                  ),
                ),
              // The target range: outlined in mint, a little outside the segment.
              if (tz != null)
                AnimatedPositioned(
                  duration: motion(context, Motion.medium),
                  curve: Motion.enter,
                  left: x(bounds[tz - 1]) - 3,
                  width: x(bounds[tz]) - x(bounds[tz - 1]) + 6,
                  top: _barTop - 3,
                  height: _bar + 6,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: t.mint, width: 2),
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ),
                ),
              // The boundaries in bpm, centered on the segment edges.
              for (final b in bounds)
                Positioned(
                  left: x(b) - 20,
                  width: 40,
                  top: _barTop + _bar + 6,
                  child: Text(
                    '$b',
                    textAlign: TextAlign.center,
                    style: AppType.caption.copyWith(
                      color: t.textSecondary,
                      fontSize: 11,
                      fontFeatures: AppType.tabular,
                    ),
                  ),
                ),
              // Where the heart rate is now: the value in a small tag, a pointer to the bar.
              AnimatedPositioned(
                duration: motion(context, Motion.slow),
                curve: Motion.enter,
                left: (marker ?? _side) - 24,
                top: 0,
                width: 48,
                height: _barTop - 2,
                child: AnimatedOpacity(
                  key: const ValueKey('live-gauge-marker'),
                  duration: motion(context, Motion.medium),
                  opacity: marker == null ? 0 : 1,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.text,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          bpm == null ? '' : '${bpm!.round()}',
                          style: AppType.caption.copyWith(
                            color: t.onMint,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 1,
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                      ),
                      CustomPaint(
                        size: const Size(12, 6),
                        painter: _PointerPainter(t.text),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PointerPainter extends CustomPainter {
  _PointerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PointerPainter o) => o.color != color;
}

/// The current step as a thin ring that drains smoothly while the step goes, with the step name inside above the big countdown.
/// [progress] is the share of the step that will be done one second from now (the ring glides there over that second, so it is continuous
/// and in step with the timer); [size] comes from the layout.
class StepRing extends StatelessWidget {
  const StepRing({
    super.key,
    required this.name,
    required this.stepIndex,
    required this.secondsLeft,
    required this.progress,
    required this.color,
    required this.size,
    this.checkOverlay,
  });
  final String name;
  final int stepIndex;
  final int secondsLeft;
  final double progress;
  final Color color;
  final double size;

  /// The checkmark that bursts out when a step ends.
  final Widget? checkOverlay;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final stroke = (size * 0.045).clamp(5.0, 10.0);
    final nameSize = (size * 0.115).clamp(13.0, 26.0);
    // A step change: the new name fades and slides in (a new widget per step, so there is never a second name on screen).
    final nameText = Text(
      name,
      key: const ValueKey('live-step-name'),
      maxLines: 1,
      textAlign: TextAlign.center,
      style: AppType.titleL.copyWith(fontSize: nameSize, color: t.text),
    );
    final nameWidget = reduceMotion(context)
        ? nameText
        : nameText
              .animate(key: ValueKey(stepIndex))
              .fadeIn(duration: Motion.medium, curve: Motion.enter)
              .moveY(
                begin: 10,
                end: 0,
                duration: Motion.medium,
                curve: Motion.enter,
              );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Keyed by the step: a new step restarts the ring full, without gliding backwards.
          TweenAnimationBuilder<double>(
            key: ValueKey('ring-$stepIndex'),
            tween: Tween(end: (1 - progress).clamp(0.0, 1.0)),
            duration: motion(context, const Duration(seconds: 1)),
            curve: Curves.linear,
            builder: (_, remaining, _) => SRing(
              value: remaining,
              size: size,
              stroke: stroke,
              color: color,
              track: t.track,
              animate: false,
              child: SizedBox(
                width: size * 0.7,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(fit: BoxFit.scaleDown, child: nameWidget),
                    SizedBox(height: size * 0.015),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        mmss(secondsLeft),
                        key: const ValueKey('live-step-timer'),
                        style: AppType.displayXL.copyWith(
                          fontSize: size * 0.29,
                          height: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ?checkOverlay,
        ],
      ),
    );
  }
}

/// Every step of the session as a labeled segment (width = its length; easier steps are a little lower): done, current (outlined, filling,
/// slightly larger), upcoming. A label is shown when it fits (W = warm-up, C = cool-down, Run, Walk…).
class StepTimeline extends StatelessWidget {
  const StepTimeline({
    super.key,
    required this.steps,
    required this.currentIndex,
    required this.fraction,
    required this.height,
  });
  final List<SessionStep> steps;
  final int currentIndex;
  final double fraction;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final total = steps.fold<int>(0, (a, s) => a + s.seconds);
    return SizedBox(
      key: const ValueKey('live-progress'),
      height: height,
      child: LayoutBuilder(
        builder: (context, c) {
          final avail = c.maxWidth - 2.0 * (steps.length - 1);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < steps.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                () {
                  final s = steps[i];
                  final w = total == 0 ? 0.0 : avail * s.seconds / total;
                  final current = i == currentIndex;
                  final done = i < currentIndex;
                  final label = stepShortName(s);
                  final fits = w >= label.length * 6.4 + 8;
                  // Easier steps are lower, so the shape of the session reads at a glance; the current one is full height.
                  final h = current
                      ? height
                      : (height *
                                (0.6 +
                                    0.4 * ((s.zone - 1) / 4).clamp(0.0, 1.0)))
                            .clamp(8.0, height)
                            .toDouble();
                  final fg = done
                      ? t.onMint
                      : (current ? t.text : t.textSecondary);
                  return SizedBox(
                    width: w,
                    height: height,
                    child: Align(
                      alignment: Alignment.center,
                      child: AnimatedContainer(
                        duration: motion(context, Motion.medium),
                        curve: Motion.enter,
                        height: h,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: done ? t.mint : t.raised,
                          borderRadius: BorderRadius.circular(
                            height <= 16 ? 4 : 6,
                          ),
                          border: current
                              ? Border.all(color: t.mint, width: 1.5)
                              : null,
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (current)
                              Positioned.fill(
                                child: TweenAnimationBuilder<double>(
                                  key: ValueKey('seg-$i'),
                                  tween: Tween(end: fraction.clamp(0.0, 1.0)),
                                  duration: motion(
                                    context,
                                    const Duration(seconds: 1),
                                  ),
                                  curve: Curves.linear,
                                  builder: (_, f, _) => FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: f,
                                    child: ColoredBox(
                                      color: t.mint.withValues(alpha: 0.5),
                                    ),
                                  ),
                                ),
                              ),
                            if (fits)
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                softWrap: false,
                                style: AppType.caption.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  height: 1,
                                  color: fg,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }(),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Elapsed time, % of the time in the target zone so far, average heart rate: three equal tiles, or (when space is tight) one line.
/// A missing value is "--" in the same style as a number.
class LiveStatsRow extends StatelessWidget {
  const LiveStatsRow({
    super.key,
    required this.elapsed,
    required this.inZonePct,
    required this.avgHr,
    required this.compact,
  });
  final int elapsed;
  final double? inZonePct;
  final double? avgHr;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = [
      ('live-elapsed', 'elapsed', mmss(elapsed)),
      (
        'live-inzone',
        'in zone',
        inZonePct == null ? '--' : '${inZonePct!.round()}%',
      ),
      ('live-avg-hr', 'avg HR', avgHr == null ? '--' : '${avgHr!.round()}'),
    ];
    if (compact) {
      return Row(
        children: [
          for (final (key, label, value) in items)
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        value,
                        key: ValueKey(key),
                        style: AppType.number.copyWith(fontSize: 16),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        label,
                        style: AppType.caption.copyWith(color: t.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        items[i].$3,
                        key: ValueKey(items[i].$1),
                        style: AppType.number.copyWith(fontSize: 22),
                      ),
                      Text(
                        items[i].$2,
                        style: AppType.caption.copyWith(color: t.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The machine level stepper. Roomy: the level with "Suggested: Level N" under it. Compact: just the stepper (the suggestion is in the step line).
class LevelRow extends StatelessWidget {
  const LevelRow({
    super.key,
    required this.level,
    required this.suggestedLevel,
    required this.compact,
    required this.onMinus,
    required this.onPlus,
  });
  final double? level;
  final int? suggestedLevel;
  final bool compact;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          SIconButton(
            key: const ValueKey('live-level-minus'),
            icon: Icons.remove_rounded,
            label: 'Level down',
            onPressed: onMinus,
          ),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    level == null ? 'Level' : 'Level ${level!.round()}',
                    key: const ValueKey('live-level'),
                    style: AppType.title.copyWith(fontSize: 19),
                  ),
                  if (!compact && suggestedLevel != null)
                    Text(
                      'Suggested: Level $suggestedLevel',
                      key: const ValueKey('live-suggestion'),
                      style: AppType.caption.copyWith(color: t.mint),
                    ),
                ],
              ),
            ),
          ),
          SIconButton(
            key: const ValueKey('live-level-plus'),
            icon: Icons.add_rounded,
            label: 'Level up',
            onPressed: onPlus,
          ),
        ],
      ),
    );
  }
}

/// Color of the status pill: mint in the zone, amber to slow down, a cool (not blue) tone to speed up, grey without a heart rate.
Color hintColor(LiveHint h) => switch (h) {
  LiveHint.inZone => AppColors.primary,
  LiveHint.easeOff || LiveHint.walkUntil => AppColors.warning,
  LiveHint.pickUp => AppColors.cool,
  LiveHint.byFeel || LiveHint.effort => AppColors.textSecondary,
};

IconData hintIcon(LiveHint h) => switch (h) {
  LiveHint.inZone => Icons.check_circle_rounded,
  LiveHint.easeOff || LiveHint.walkUntil => Icons.arrow_downward_rounded,
  LiveHint.pickUp => Icons.arrow_upward_rounded,
  LiveHint.byFeel || LiveHint.effort => Icons.timer_outlined,
};

/// The one line of instruction as a colored pill (the color of what to do).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.text,
    required this.color,
    required this.icon,
    required this.height,
    this.big = false,
  });
  final String text;
  final Color color;
  final IconData icon;
  final double height;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedContainer(
        duration: motion(context, Motion.medium),
        curve: Motion.enter,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: big ? 22 : 18, color: color),
              const SizedBox(width: 8),
              AnimatedDefaultTextStyle(
                duration: motion(context, Motion.medium),
                style: AppType.title.copyWith(
                  fontSize: big ? 19 : 16,
                  color: color,
                ),
                child: Text(
                  text,
                  key: const ValueKey('live-guidance'),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The debug overlay: how long samples take to get from the Watch into Health and to the app.
class HrDebugOverlay extends StatelessWidget {
  const HrDebugOverlay({
    super.key,
    required this.count,
    required this.lastDelay,
    required this.stats,
  });
  final int count;
  final Duration? lastDelay;
  final HrDelayStats? stats;

  @override
  Widget build(BuildContext context) {
    String s(Duration? d) =>
        d == null ? '--' : '${(d.inMilliseconds / 1000).toStringAsFixed(1)} s';
    return Container(
      key: const ValueKey('live-hr-debug'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        'Health sync delay · $count samples\nlast ${s(lastDelay)} · min ${s(stats?.min)} · median ${s(stats?.median)} · max ${s(stats?.max)}',
        style: AppType.caption.copyWith(
          color: AppColors.textPrimary,
          fontSize: 11,
          fontFeatures: AppType.tabular,
        ),
      ),
    );
  }
}
