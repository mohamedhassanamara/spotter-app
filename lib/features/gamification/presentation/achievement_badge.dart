import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/achievement_palette.dart';
import '../../../core/ui/ui.dart';
import '../../ranks/domain/ranks.dart';
import '../../ranks/presentation/rank_badge.dart' show EmblemPainter;
import '../domain/achievement_tracks.dart';
import '../domain/achievements.dart';

IconData _glyph(AchievementType t) => switch (t) {
      AchievementType.sessions => Icons.fitness_center_rounded,
      AchievementType.streakDays => Icons.local_fire_department_rounded,
      AchievementType.prs => Icons.emoji_events_rounded,
      AchievementType.totalVolumeKg => Icons.scale_rounded,
      AchievementType.totalSets => Icons.done_all_rounded,
      AchievementType.maxSessionVolumeKg => Icons.bolt_rounded,
      AchievementType.level => Icons.keyboard_double_arrow_up_rounded,
      AchievementType.bestExerciseTier => Icons.military_tech_rounded,
      AchievementType.overallTier => Icons.accessibility_new_rounded,
      AchievementType.musclesAtTier => Icons.star_rounded,
      AchievementType.regionsAtTier => Icons.layers_rounded,
      AchievementType.musclesRanked => Icons.gps_fixed_rounded,
      AchievementType.distinctExercises => Icons.explore_rounded,
      AchievementType.greenSessions => Icons.eco_rounded,
      AchievementType.sleepStreak => Icons.bedtime_rounded,
      AchievementType.fullProgramWeeks => Icons.event_available_rounded,
      AchievementType.zone2Hours => Icons.directions_run_rounded,
      AchievementType.vo2Gain => Icons.air_rounded,
      AchievementType.importedSessions => Icons.monitor_heart_rounded,
      AchievementType.planSessions => Icons.directions_run_rounded,
      AchievementType.planWeeks => Icons.event_available_rounded,
      AchievementType.plansDone => Icons.flag_rounded,
      AchievementType.hybridAthlete => Icons.all_inclusive_rounded,
    };

/// The metal of [stage] (1…): a rank's own tier where the steps are ranks, otherwise counted down from gold at the last stage.
Tier badgeTier(AchievementTrack t, int stage) {
  final i = stage.clamp(1, t.stages);
  if (t.type == AchievementType.bestExerciseTier || t.type == AchievementType.overallTier) {
    return Tier.values[t.steps[i - 1].def.threshold.toInt().clamp(0, Tier.values.length - 1)];
  }
  return Tier.values[(Tier.gold.index - (t.stages - i)).clamp(0, Tier.gold.index)];
}

/// An achievement's badge: its category's shape in the metal of the stage reached, its enamel and sign inside, one gem per stage under it.
/// The last stage adds the winner's wreath and a crest. Nothing reached yet: the same badge in cold steel.
class AchievementBadge extends StatelessWidget {
  const AchievementBadge({super.key, required this.track, this.stage, this.size = 84, this.pips = true});
  final AchievementTrack track;

  /// Shows this stage instead of the one reached.
  final int? stage;
  final double size;
  final bool pips;

  @override
  Widget build(BuildContext context) {
    final at = stage ?? track.stage;
    return Semantics(
      label: '${track.name} badge, ${at == 0 ? 'not earned yet' : 'stage $at of ${track.stages}'}',
      child: RepaintBoundary(
        child: CustomPaint(size: Size(size, size * EmblemPainter.boxAspect), painter: _BadgePainter(track, at, pips)),
      ),
    );
  }
}

/// A badge with its achievement's name under it, so it says what it is for.
class NamedBadge extends StatelessWidget {
  const NamedBadge({super.key, required this.track, required this.size, this.style});
  final AchievementTrack track;
  final double size;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        AchievementBadge(track: track, size: size),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, child: Text(track.name, maxLines: 1, style: style ?? AppType.caption.copyWith(color: context.tokens.text, fontWeight: FontWeight.w700))),
      ]);
}

/// Paints in the emblems' 120 × 130 box.
class _BadgePainter extends CustomPainter {
  _BadgePainter(this.track, this.stage, this.pips);
  final AchievementTrack track;
  final int stage;
  final bool pips;

  static const _c = Offset(60, 57);

  static List<Offset> _ring(int n, {double turn = 0}) => [
        for (var i = 0; i < n; i++) Offset(math.cos(math.pi * 2 * i / n - math.pi / 2 + turn), math.sin(math.pi * 2 * i / n - math.pi / 2 + turn)),
      ];

  /// Each category has its own outline (unit size, clockwise from the top).
  static List<Offset> _shape(AchievementCategory c) => switch (c) {
        AchievementCategory.consistency => _ring(6),
        AchievementCategory.strength => const [Offset(0, -1), Offset(0.42, -0.84), Offset(0.88, -0.78), Offset(0.84, 0.12), Offset(0.55, 0.62), Offset(0, 1.04), Offset(-0.55, 0.62), Offset(-0.84, 0.12), Offset(-0.88, -0.78), Offset(-0.42, -0.84)],
        AchievementCategory.volume => _ring(8, turn: math.pi / 8),
        AchievementCategory.exploration => const [Offset(-0.2, -1), Offset(0.2, -1), Offset(1, -0.2), Offset(1, 0.2), Offset(0.2, 1), Offset(-0.2, 1), Offset(-1, 0.2), Offset(-1, -0.2)],
        AchievementCategory.recovery => _ring(60),
        AchievementCategory.program => const [Offset(-0.62, -0.86), Offset(0.62, -0.86), Offset(0.86, -0.62), Offset(0.86, 0.62), Offset(0.62, 0.86), Offset(-0.62, 0.86), Offset(-0.86, 0.62), Offset(-0.86, -0.62)],
        AchievementCategory.cardio => _ring(6, turn: math.pi / 6),
      };

  static List<Color> _enamel(AchievementCategory c) => switch (c) {
        AchievementCategory.consistency => AchievementPalette.consistency,
        AchievementCategory.strength => AchievementPalette.strength,
        AchievementCategory.volume => AchievementPalette.volume,
        AchievementCategory.exploration => AchievementPalette.exploration,
        AchievementCategory.recovery => AchievementPalette.recovery,
        AchievementCategory.program => AchievementPalette.program,
        AchievementCategory.cardio => AchievementPalette.cardio,
      };

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 120;
    canvas.save();
    canvas.scale(k);
    final locked = stage == 0;
    final top = !locked && stage == track.stages;
    final tier = badgeTier(track, math.max(stage, 1));
    final ranked = track.type == AchievementType.bestExerciseTier || track.type == AchievementType.overallTier;
    final metal = locked ? AchievementPalette.lockedMetal : EmblemPainter.metalOf(tier);
    final enamel = locked
        ? AchievementPalette.lockedEnamel
        : ranked && tier.index > Tier.gold.index
            ? EmblemPainter.stoneOf(tier)
            : _enamel(track.category);
    Color m(double f) => EmblemPainter.shadeOf(metal, f);
    Color e(double f) => EmblemPainter.shadeOf(enamel, f);
    final r = top ? 37.0 : 44.0;
    final unit = _shape(track.category);
    List<Offset> at(double g) => [for (final p in unit) _c + p * (r * g)];
    Path poly(List<Offset> p) => Path()..addPolygon(p, true);

    if (top) {
      canvas.drawCircle(_c, 64, Paint()..shader = ui.Gradient.radial(_c, 64, [e(0.35).withValues(alpha: 0.42), e(0.4).withValues(alpha: 0.12), e(0.4).withValues(alpha: 0)], const [0.4, 0.72, 1]));
      EmblemPainter.paintLaurel(canvas, tier.index < Tier.gold.index ? Tier.gold : tier, fine: k > 0.42);
    }

    // The setting: two bevels around the enamel, each side lit by where it faces (the lamp is at the upper left).
    final outer = at(1), ridge = at(0.89), inner = at(0.77);
    canvas.drawPath(poly(outer).shift(const Offset(0, 2.2)), Paint()..color = AchievementPalette.shade.withValues(alpha: 0.45));
    canvas.drawPath(poly(outer), Paint()..color = m(0.95));
    void bevel(List<Offset> a, List<Offset> b, bool inward) {
      for (var i = 0; i < a.length; i++) {
        final j = (i + 1) % a.length;
        final mid = (a[i] + a[j]) / 2 - _c, d = mid / mid.distance;
        final light = (d.dx * -0.55 + d.dy * -0.83) * (inward ? -1 : 1);
        final paint = Paint()..color = m(0.46 - light * 0.42);
        final side = poly([a[i], a[j], b[j], b[i]]);
        canvas.drawPath(side, paint);
        // Closes the hairline between neighbours.
        canvas.drawPath(side, paint..style = PaintingStyle.stroke..strokeWidth = 0.4);
      }
    }

    bevel(at(0.98), ridge, false);
    bevel(ridge, inner, true);
    if (k > 0.42) {
      canvas.drawPath(poly(ridge), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = m(0).withValues(alpha: locked ? 0.25 : 0.8));
    }

    // The enamel, deeper toward the bottom, with one clean reflection across its upper left.
    final field = poly(inner);
    canvas.drawPath(field, Paint()..shader = ui.Gradient.radial(_c + Offset(-r * 0.25, -r * 0.4), r * 1.35, [e(0.28), e(0.62), e(0.95)], const [0, 0.55, 1]));
    canvas.save();
    canvas.clipPath(field);
    if (!locked) {
      canvas.drawPath(
        Path()
          ..moveTo(_c.dx - r, _c.dy - r)
          ..lineTo(_c.dx + r * 0.55, _c.dy - r)
          ..lineTo(_c.dx - r * 0.6, _c.dy + r * 0.5)
          ..lineTo(_c.dx - r, _c.dy + r * 0.5)
          ..close(),
        Paint()..color = AchievementPalette.shine.withValues(alpha: 0.11),
      );
    }
    canvas.drawPath(field, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = e(1).withValues(alpha: 0.6));
    canvas.restore();

    _sign(canvas, r * 1.02, locked);

    if (top) EmblemPainter.paintGem(canvas, Offset(60, _c.dy + unit.map((p) => p.dy).reduce(math.min) * r), 5.6, 7.6, enamel, metal);
    if (pips) _stages(canvas, enamel, metal);
    canvas.restore();
  }

  /// The sign, struck in pale metal over its own shadow.
  void _sign(Canvas canvas, double s, bool locked) {
    final icon = _glyph(track.type);
    TextPainter draw(Paint p) => TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(text: String.fromCharCode(icon.codePoint), style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: s, height: 1, foreground: p)),
        )..layout();
    final shadow = draw(Paint()..color = AchievementPalette.shade.withValues(alpha: 0.45));
    final o = _c - Offset(shadow.width / 2, shadow.height / 2);
    shadow.paint(canvas, o + const Offset(0, 2));
    shadow.dispose();
    final colors = locked ? AchievementPalette.lockedGlyph : [AchievementPalette.shine, EmblemPainter.shadeOf(EmblemPainter.metalOf(Tier.silver), 0.42)];
    final sign = draw(Paint()..shader = ui.Gradient.linear(_c - Offset(0, s * 0.4), _c + Offset(0, s * 0.45), colors));
    sign.paint(canvas, o);
    sign.dispose();
  }

  void _stages(Canvas canvas, List<Color> enamel, List<Color> metal) {
    final n = track.stages;
    if (n < 2) return;
    final gap = math.min(13.0, 84 / n), half = math.min(4.8, gap * 0.4);
    for (var i = 0; i < n; i++) {
      final c = Offset(60 + (i - (n - 1) / 2) * gap, 120);
      if (i < stage) {
        EmblemPainter.paintGem(canvas, c, half, half * 1.35, enamel, metal);
      } else {
        final d = Path()..addPolygon([c + Offset(0, -half * 1.2), c + Offset(half * 0.9, 0), c + Offset(0, half * 1.2), c + Offset(-half * 0.9, 0)], true);
        canvas.drawPath(d, Paint()..color = AchievementPalette.lockedEnamel[1]);
        canvas.drawPath(d, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = AchievementPalette.lockedMetal[0]);
      }
    }
  }

  @override
  bool shouldRepaint(_BadgePainter old) => old.stage != stage || old.track.type != track.type || old.pips != pips || old.track.stages != track.stages;
}
