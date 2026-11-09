import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/animation.dart';

/// Every size on the live session screen, worked out from the space that is really there, so the screen never scrolls and nothing is cut off.
///
/// Priority when space is tight: controls > step + timer > heart rate + zone status > timeline + "Next" > stats row > machine hint.
/// [compute] tries four levels of compactness, from roomy to tight; the first one whose minimum sizes fit wins, and the room that is left over
/// goes to the timer ring first, then to the heart-rate number, then to the gaps. Lower-priority things compact first: the stats become one line,
/// the machine hint merges into the step line ("Level 7 suggested"), the timeline gets thinner. If even the tightest level does not fit (huge
/// accessibility text), the whole screen is scaled down as a last resort ([scale]).
///
/// The numbers are animated as a whole ([lerp]): when the heart rate arrives or goes, the sections grow and shrink together, so the sum never
/// exceeds the space between the two states.
class LiveMetrics {
  const LiveMetrics({
    required this.landscape,
    required this.statsCompact,
    required this.levelCompact,
    required this.ring,
    required this.hrFont,
    required this.hrH,
    required this.gauge,
    required this.pill,
    required this.target,
    required this.timeline,
    required this.next,
    required this.stats,
    required this.level,
    required this.button,
    required this.gap,
    required this.width,
    required this.height,
    required this.scale,
  });

  final bool landscape;

  /// The stats are one line (not three tiles); the level row is just the stepper, its suggestion is part of the step line.
  final bool statsCompact, levelCompact;

  /// Diameter of the timer ring, font size of the heart-rate number, height of the heart-rate block.
  final double ring, hrFont, hrH;
  final double gauge, pill, target, timeline, next, stats, level, button, gap;

  /// The size the layout is built at (larger than the screen when [scale] < 1).
  final double width, height;
  final double scale;

  static const double gaugeHeight = 60;
  static const double pillHeight = 34;
  static const double waitingHeight = 34;
  static const double targetHeight = 20;
  static const double nextHeight = 18;

  /// The heart-rate block: the number, then the zone name and the age of the reading.
  static double heroHeight(double font) => font + 4 + 22;

  static LiveMetrics compute({
    required double width,
    required double height,
    required bool landscape,
    required bool hasHr,
    required bool hasLevel,
    required bool big,
  }) {
    final levels = landscape ? _landscape : _portrait;
    final ringPref = big ? 340.0 : 300.0;
    final hrPref = big ? 140.0 : 100.0;
    final colW = landscape ? (width - 16) / 2 : width;
    final ringMax = math.min(ringPref, colW);

    for (var i = 0; i < levels.length; i++) {
      final lv = levels[i];
      final isLast = i == levels.length - 1;
      final ringMin = math.min(lv.ringMin, ringMax);
      final hrMinH = hasHr ? heroHeight(lv.hrMin) : waitingHeight;
      final levelH = hasLevel ? lv.level : 0.0;
      final hrBlock = hrMinH;
      final stepBlock = ringMin + 2 + targetHeight;
      final timeBlock = lv.timeline + 4 + nextHeight;
      final statsBlock = lv.statsCompact ? 22.0 : 54.0;

      double needed;
      double neededLeft = 0, neededRight = 0;
      int count;
      if (landscape) {
        final left = [
          hrBlock,
          gaugeHeight,
          pillHeight,
          statsBlock,
          if (hasLevel) levelH,
        ];
        final right = [stepBlock, timeBlock, lv.button];
        neededLeft =
            left.fold(0.0, (a, b) => a + b) + lv.gap * (left.length - 1);
        neededRight =
            right.fold(0.0, (a, b) => a + b) + lv.gap * (right.length - 1);
        needed = math.max(neededLeft, neededRight);
        count = math.max(left.length, right.length) - 1;
      } else {
        final all = [
          hrBlock,
          gaugeHeight,
          pillHeight,
          stepBlock,
          timeBlock,
          statsBlock,
          if (hasLevel) levelH,
        ];
        needed =
            all.fold(0.0, (a, b) => a + b) + lv.gap * all.length + lv.button;
        neededLeft = needed;
        neededRight = needed;
        count = all.length;
      }
      final fits = needed <= height;
      if (!fits && !isLast) continue;

      if (!fits) {
        // Nothing fits: build at the tightest level and scale the whole screen down.
        final scale = height / needed;
        return LiveMetrics(
          landscape: landscape,
          statsCompact: lv.statsCompact,
          levelCompact: lv.levelCompact,
          ring: ringMin,
          hrFont: lv.hrMin,
          hrH: hasHr ? heroHeight(lv.hrMin) : waitingHeight,
          gauge: gaugeHeight,
          pill: pillHeight,
          target: targetHeight,
          timeline: lv.timeline,
          next: nextHeight,
          stats: statsBlock,
          level: levelH,
          button: lv.button,
          gap: lv.gap,
          width: width / scale,
          height: needed,
          scale: scale,
        );
      }

      // Room left over: the timer ring grows first, then the heart-rate number, then the gaps.
      double ringGrow, hrGrow, leftover;
      if (landscape) {
        // Two columns: the ring grows in the right one, the number in the left one; the gaps take what the tighter column has left.
        ringGrow = math.min(ringMax - ringMin, height - neededRight);
        hrGrow = hasHr ? math.min(hrPref - lv.hrMin, height - neededLeft) : 0;
        leftover = math.min(
          height - neededRight - ringGrow,
          height - neededLeft - hrGrow,
        );
      } else {
        var extra = height - needed;
        ringGrow = math.min(ringMax - ringMin, extra);
        extra -= ringGrow;
        hrGrow = hasHr ? math.min(hrPref - lv.hrMin, extra) : 0;
        leftover = extra - hrGrow;
      }
      final ring = ringMin + ringGrow;
      final font = lv.hrMin + hrGrow;
      final gap =
          lv.gap + math.min(22.0, math.max(0.0, leftover) / math.max(1, count));
      return LiveMetrics(
        landscape: landscape,
        statsCompact: lv.statsCompact,
        levelCompact: lv.levelCompact,
        ring: ring,
        hrFont: font,
        hrH: hasHr ? heroHeight(font) : waitingHeight,
        gauge: gaugeHeight,
        pill: pillHeight,
        target: targetHeight,
        timeline: lv.timeline,
        next: nextHeight,
        stats: statsBlock,
        level: levelH,
        button: lv.button,
        gap: gap,
        width: width,
        height: height,
        scale: 1,
      );
    }
    throw StateError('unreachable');
  }

  static LiveMetrics lerp(LiveMetrics a, LiveMetrics b, double t) {
    double l(double x, double y) => lerpDouble(x, y, t)!;
    return LiveMetrics(
      landscape: b.landscape,
      statsCompact: b.statsCompact,
      levelCompact: b.levelCompact,
      ring: l(a.ring, b.ring),
      hrFont: l(a.hrFont, b.hrFont),
      hrH: l(a.hrH, b.hrH),
      gauge: l(a.gauge, b.gauge),
      pill: l(a.pill, b.pill),
      target: l(a.target, b.target),
      timeline: l(a.timeline, b.timeline),
      next: l(a.next, b.next),
      stats: l(a.stats, b.stats),
      level: l(a.level, b.level),
      button: l(a.button, b.button),
      gap: l(a.gap, b.gap),
      width: l(a.width, b.width),
      height: l(a.height, b.height),
      scale: l(a.scale, b.scale),
    );
  }

  static const _portrait = [
    _Level(
      statsCompact: false,
      levelCompact: false,
      level: 58,
      timeline: 22,
      button: 54,
      gap: 10,
      ringMin: 150,
      hrMin: 76,
    ),
    _Level(
      statsCompact: true,
      levelCompact: false,
      level: 58,
      timeline: 22,
      button: 54,
      gap: 8,
      ringMin: 140,
      hrMin: 70,
    ),
    _Level(
      statsCompact: true,
      levelCompact: true,
      level: 44,
      timeline: 16,
      button: 44,
      gap: 6,
      ringMin: 128,
      hrMin: 62,
    ),
    _Level(
      statsCompact: true,
      levelCompact: true,
      level: 44,
      timeline: 16,
      button: 44,
      gap: 5,
      ringMin: 104,
      hrMin: 50,
    ),
  ];

  /// Landscape: the stats are always one line, the buttons always the compact size.
  static const _landscape = [
    _Level(
      statsCompact: true,
      levelCompact: false,
      level: 58,
      timeline: 22,
      button: 44,
      gap: 8,
      ringMin: 130,
      hrMin: 70,
    ),
    _Level(
      statsCompact: true,
      levelCompact: true,
      level: 44,
      timeline: 16,
      button: 44,
      gap: 6,
      ringMin: 110,
      hrMin: 58,
    ),
    _Level(
      statsCompact: true,
      levelCompact: true,
      level: 44,
      timeline: 16,
      button: 44,
      gap: 5,
      ringMin: 88,
      hrMin: 46,
    ),
  ];
}

class _Level {
  const _Level({
    required this.statsCompact,
    required this.levelCompact,
    required this.level,
    required this.timeline,
    required this.button,
    required this.gap,
    required this.ringMin,
    required this.hrMin,
  });
  final bool statsCompact, levelCompact;
  final double level, timeline, button, gap, ringMin, hrMin;
}

/// Tweens between two [LiveMetrics] (for `TweenAnimationBuilder`).
class LiveMetricsTween extends Tween<LiveMetrics> {
  LiveMetricsTween({super.begin, super.end});

  @override
  LiveMetrics lerp(double t) => LiveMetrics.lerp(begin ?? end!, end!, t);
}
