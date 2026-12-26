import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/muscles.dart';
import '../../../core/ui/ui.dart';
import '../data/body_map.dart';
import '../domain/body_regions.dart';
import '../domain/ranks.dart';
import 'rank_badge.dart';
import '../../recovery/domain/recovery.dart';

final bodyMapProvider = FutureProvider<BodyMap>((ref) => BodyMap.load());

enum BodyGraphMode {
  ranks('Rank'),
  recovery('Recovery'),
  volume('Volume');

  const BodyGraphMode(this.label);
  final String label;

  static BodyGraphMode fromName(String? n) => values.firstWhere((m) => m.name == n, orElse: () => ranks);
}

/// Colour of a volume heatmap bucket.
Color volumeColor(VolumeLevel level) => switch (level) {
      VolumeLevel.none => AppColors.unranked,
      VolumeLevel.under => AppColors.volumeUnder,
      VolumeLevel.low => AppColors.volumeLow,
      VolumeLevel.onTrack => AppColors.green,
      VolumeLevel.high => AppColors.streak,
      VolumeLevel.new_ => AppColors.warning,
    };

String volumeLabel(VolumeLevel level) => switch (level) {
      VolumeLevel.none => 'Not trained',
      VolumeLevel.under => 'Under-trained',
      VolumeLevel.low => 'Below usual',
      VolumeLevel.onTrack => 'On track',
      VolumeLevel.high => 'Above 1.5×',
      VolumeLevel.new_ => 'New this week',
    };

Color recoveryColor(RecoveryBand? band) => switch (band) {
      RecoveryBand.ready => AppColors.green,
      RecoveryBand.recovering => AppColors.yellow,
      RecoveryBand.fatigued => AppColors.red,
      null => AppColors.unranked,
    };

/// Front and back side by side (no flipping): flat muscle shapes filled by tier (Rank), recovery band
/// (Recovery) or last-7-days volume (Volume), thin dark outlines between regions. The selected muscle
/// gets an outline glow.
///
/// It moves like a physical thing: when it first appears the muscles light up from head to toe; switching mode cross-fades every
/// muscle from its old color to its new one ([Motion.slow]); a tapped muscle's outline lands with a pulse. Under Reduce Motion
/// all of that is instant.
class AnatomyGraph extends ConsumerStatefulWidget {
  const AnatomyGraph({
    super.key,
    required this.mode,
    required this.scores,
    required this.volume,
    this.recovery,
    required this.onTap,
    this.selected,
    this.selectedOnBack = false,
    this.callout,
  });

  final BodyGraphMode mode;
  final Map<Muscle, RankScore?> scores;
  final Map<Muscle, GroupVolume> volume;
  final RecoveryState? recovery;
  final Muscle? selected;

  /// Which figure the selected muscle was tapped on (where [callout] goes).
  final bool selectedOnBack;

  /// Name + badge shown above the selected muscle before its sheet opens.
  final Widget? callout;
  final void Function(Muscle muscle, bool back) onTap;

  /// The muscle's tier gradient (lighter, deeper) in rank mode when it is ranked; flat colours otherwise.
  (Color, Color)? gradientFor(Muscle m) =>
      mode == BodyGraphMode.ranks && scores[m] != null ? tierMuscles[scores[m]!.tier.index] : null;

  Color colorFor(Muscle m) => switch (mode) {
        BodyGraphMode.ranks => scores[m] == null ? AppColors.unranked : tierColors[scores[m]!.tier.index],
        BodyGraphMode.volume => volumeColor(volumeLevel(volume[m])),
        BodyGraphMode.recovery => recoveryColor(recovery?.of(m).band),
      };

  /// The two ends of a muscle's fill (the same color twice when it is flat).
  (Color, Color) fillFor(Muscle m) => gradientFor(m) ?? (colorFor(m), colorFor(m));

  @override
  ConsumerState<AnatomyGraph> createState() => _AnatomyGraphState();
}

class _AnatomyGraphState extends ConsumerState<AnatomyGraph> with TickerProviderStateMixin {
  /// 0 → 1: the muscles light up from head to toe, once.
  late final AnimationController _reveal = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  /// 0 → 1: from the previous mode's fills to the current ones.
  late final AnimationController _blend = AnimationController(vsync: this, duration: Motion.slow, value: 1);

  /// 0 → 1: the selection outline landing on the tapped muscle.
  late final AnimationController _pulse = AnimationController(vsync: this, duration: Motion.springDuration, value: 1);

  Map<Muscle, (Color, Color)> _from = const {};
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    // Created now, not on first use (the map may still be loading): a controller must never be born in dispose().
    _reveal.value = 0;
    _blend.value = 1;
    _pulse.value = 1;
  }

  @override
  void didUpdateWidget(AnatomyGraph old) {
    super.didUpdateWidget(old);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // (Also when only the colors change: a new week of sets, the "What if" slider.)
    if (!still && Muscle.values.any((m) => old.fillFor(m) != widget.fillFor(m))) {
      // Start from what is on screen right now (also in the middle of a blend).
      _from = {for (final m in Muscle.values) m: _shown(m, old)};
      _blend.forward(from: 0);
    }
    if (widget.selected != null && widget.selected != old.selected && !still) _pulse.forward(from: 0);
  }

  (Color, Color) _shown(Muscle m, AnatomyGraph w) {
    final to = w.fillFor(m);
    final from = _from[m];
    final t = Motion.standard.transform(_blend.value);
    if (from == null || t >= 1) return to;
    return (Color.lerp(from.$1, to.$1, t)!, Color.lerp(from.$2, to.$2, t)!);
  }

  @override
  void dispose() {
    _reveal.dispose();
    _blend.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final map = ref.watch(bodyMapProvider);
    return map.when(
      // As tall as the figures: nothing below moves when they arrive (they then light up).
      loading: () => const AspectRatio(aspectRatio: 0.98, child: SizedBox()),
      error: (e, _) => Text('Body map failed to load: $e'),
      data: (m) {
        if (!_revealed) {
          _revealed = true;
          if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
            _reveal.value = 1;
          } else {
            _reveal.forward();
          }
        }
        final label = AppType.label.copyWith(fontSize: 12, color: AppColors.textTertiary);
        final repaint = Listenable.merge([_reveal, _blend, _pulse]);
        Widget side(BodyView v, String key, String title) => Expanded(
              child: Column(children: [
                _ViewCanvas(
                  key: ValueKey(key),
                  view: v,
                  fill: (muscle) => _shown(muscle, widget),
                  reveal: _reveal,
                  pulse: _pulse,
                  repaint: repaint,
                  selected: widget.selected,
                  callout: widget.selected != null && widget.selectedOnBack == (key == 'body-back') ? widget.callout : null,
                  onTap: (muscle) => widget.onTap(muscle, key == 'body-back'),
                ),
                const SizedBox(height: 6),
                Text(title, style: label),
              ]),
            );
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          side(m.front, 'body-front', 'Front'),
          const SizedBox(width: 12),
          side(m.back, 'body-back', 'Back'),
        ]);
      },
    );
  }
}

class _ViewCanvas extends StatelessWidget {
  const _ViewCanvas({super.key, required this.view, required this.fill, required this.selected, required this.onTap, this.callout, this.reveal, this.pulse, this.repaint});

  final BodyView view;

  /// The two ends of a muscle's fill, read at paint time (so it can be mid-animation).
  final (Color, Color) Function(Muscle) fill;
  final Muscle? selected;
  final ValueChanged<Muscle> onTap;
  final Widget? callout;

  /// See [_AnatomyGraphState]; null: no animation (the figures on an exercise page).
  final Animation<double>? reveal, pulse;
  final Listenable? repaint;

  @override
  Widget build(BuildContext context) {
    final b = view.bounds;
    return AspectRatio(
      aspectRatio: b.width / b.height,
      child: LayoutBuilder(
        builder: (context, c) {
          final painter = _AnatomyPainter(view: view, fill: fill, selected: selected, reveal: reveal, pulse: pulse, repaint: repaint);
          final target = selected == null || callout == null ? null : view.boundsOf(selected!);
          final anchor = target == null ? null : MatrixUtils.transformPoint(painter._transform(c.biggest), target.topCenter);
          return Stack(clipBehavior: Clip.none, children: [
            GestureDetector(
              onTapUp: (d) {
                final g = painter.muscleAt(d.localPosition, c.biggest);
                if (g != null) {
                  Haptics.select();
                  onTap(g);
                }
              },
              // Its own layer: while it animates, nothing around it repaints.
              child: RepaintBoundary(child: CustomPaint(size: c.biggest, painter: painter)),
            ),
            // The callout pops out of the muscle it names, and fades when it closes.
            Positioned.fill(
              child: IgnorePointer(
                child: Swap(
                  id: anchor == null ? 'none' : selected!,
                  fill: true,
                  child: anchor == null
                      ? const SizedBox.expand()
                      : Padding(
                          padding: EdgeInsets.only(top: math.max(0, anchor.dy - 40)),
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            minHeight: 0,
                            maxHeight: double.infinity,
                            child: PopIn(from: 0.7, duration: Motion.medium, child: callout!),
                          ),
                        ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// Lays the figure's light over its flat colours: they keep their hue, from deep shade to highlight.
void paintBodyLight(Canvas canvas, BodyView view) {
  final light = view.light.value;
  if (light == null) return;
  canvas.save();
  canvas.clipPath(view.outline);
  canvas.drawImageRect(
    light,
    Offset.zero & Size(light.width.toDouble(), light.height.toDouble()),
    view.bounds,
    Paint()
      ..blendMode = BlendMode.hardLight
      ..filterQuality = FilterQuality.medium,
  );
  canvas.restore();
}

class _AnatomyPainter extends CustomPainter {
  _AnatomyPainter({required this.view, required this.fill, required this.selected, this.reveal, this.pulse, Listenable? repaint}) : super(repaint: Listenable.merge([repaint, view.light]));

  final BodyView view;
  final (Color, Color) Function(Muscle) fill;
  final Muscle? selected;
  final Animation<double>? reveal, pulse;

  static Color get _structure => Color.lerp(AppColors.bodyBase, Colors.white, 0.10)!;
  static Color get _neutral => Color.lerp(_structure, Colors.white, 0.10)!;

  double _scale(Size size) => math.min(size.width / view.bounds.width, size.height / view.bounds.height);

  Matrix4 _transform(Size size) {
    final b = view.bounds;
    final s = _scale(size);
    final dx = (size.width - b.width * s) / 2 - b.left * s;
    final dy = (size.height - b.height * s) / 2 - b.top * s;
    return Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  Muscle? muscleAt(Offset p, Size size) {
    final inv = Matrix4.inverted(_transform(size));
    final local = MatrixUtils.transformPoint(inv, p);
    for (final r in view.parts.reversed) {
      if (r.muscle != null && r.path.contains(local)) return r.muscle;
    }
    // Forgiving taps: the nearest muscle within ~14 screen px.
    final radius = 14 / _scale(size);
    Muscle? best;
    var bestD = radius;
    for (final r in view.parts) {
      if (r.muscle == null) continue;
      final d = (r.path.getBounds().center - local).distance;
      if (d < bestD) {
        bestD = d;
        best = r.muscle;
      }
    }
    return best;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = _scale(size);
    final lit = reveal?.value ?? 1;
    canvas.save();
    canvas.transform(_transform(size).storage);
    // One body under everything: the muscles sit inside it, and its colour is the line between them.
    final b = view.bounds;
    canvas.drawPath(
      view.outline,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(_structure, Colors.white, 0.07)!, _structure]).createShader(b),
    );
    canvas.drawPath(
      view.outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8 / s
        ..color = Color.lerp(_structure, Colors.white, 0.14)!,
    );
    for (final r in view.parts) {
      final g = r.muscle;
      final bounds = r.path.getBounds();
      if (r.role != RegionRole.muscle || g == null) {
        canvas.drawPath(r.path, Paint()..color = _neutral);
        continue;
      }
      var (c1, c2) = fill(g);
      if (lit < 1) {
        // The light travels from head to toe: a muscle turns on as the front passes its center.
        final y = ((bounds.center.dy - view.bounds.top) / view.bounds.height).clamp(0.0, 1.0);
        final on = Curves.easeOut.transform(((lit * 1.35 - y) / 0.35).clamp(0.0, 1.0));
        c1 = Color.lerp(AppColors.unranked, c1, on)!;
        c2 = Color.lerp(AppColors.unranked, c2, on)!;
      }
      canvas.drawPath(
        r.path,
        c1 == c2
            ? (Paint()..color = c1)
            : (Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c1, c2]).createShader(bounds)),
      );
    }
    paintBodyLight(canvas, view);
    // Selected muscle: outline glow on top. It lands wide and bright and settles on the spring.
    if (selected != null) {
      final settle = 1 - Motion.spring.transform(pulse?.value ?? 1);
      for (final r in view.parts.where((p) => p.muscle == selected)) {
        if (settle > 0.01) canvas.drawPath(r.path, Paint()..color = Colors.white.withValues(alpha: (0.35 * settle).clamp(0.0, 1.0)));
        canvas.drawPath(
          r.path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (6 + 8 * settle) / s
            ..color = Colors.white.withValues(alpha: 0.55)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, (4 + 4 * settle.abs()) / s),
        );
        canvas.drawPath(
          r.path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2 / s
            ..strokeJoin = StrokeJoin.round
            ..color = Colors.white,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AnatomyPainter old) => true;
}

/// Small body silhouette (the view that shows [muscle]) with that muscle highlighted in [color],
/// cropped around the torso or legs so the muscle is visible at thumbnail size.
class MuscleThumbnail extends ConsumerWidget {
  const MuscleThumbnail({super.key, required this.muscle, required this.color, this.size = 44});

  final Muscle muscle;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final map = ref.watch(bodyMapProvider).value;
    return SizedBox(
      width: size,
      height: size,
      child: map == null ? null : CustomPaint(painter: _ThumbPainter(map.viewFor(muscle), muscle, color)),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.view, this.muscle, this.color) : super(repaint: view.light);
  final BodyView view;
  final Muscle muscle;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final target = view.boundsOf(muscle) ?? view.bounds;
    // A square window centred on the muscle, at least a third of the body tall.
    final side = math.max(view.bounds.height / 3, math.max(target.width, target.height) * 1.6);
    final win = Rect.fromCenter(center: target.center, width: side, height: side);
    final s = size.width / side;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(-win.left * s, -win.top * s);
    canvas.scale(s);
    canvas.drawPath(view.outline, Paint()..color = AppColors.bodyBase);
    for (final p in view.parts) {
      final c = p.muscle == muscle
          ? color
          : switch (p.role) {
              RegionRole.structure => AppColors.bodyStructure,
              _ => AppColors.unranked,
            };
      canvas.drawPath(p.path, Paint()..color = c);
    }
    paintBodyLight(canvas, view);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ThumbPainter old) => old.view != view || old.muscle != muscle || old.color != color;
}

/// Callout shown on tap before the sheet opens: badge + muscle name (+ the mode's value).
class MuscleCallout extends StatelessWidget {
  const MuscleCallout({super.key, required this.muscle, this.score, this.trailing});
  final Muscle muscle;
  final RankScore? score;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('muscle-callout'),
        padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
        decoration: BoxDecoration(
          color: AppColors.surfaceTop,
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 12)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          RankBadge(score: score, size: BadgeSize.small, width: 22, animate: false),
          const SizedBox(width: 6),
          Flexible(child: Text(muscle.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, fontSize: 13))),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            Flexible(child: Text(trailing!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textSecondary))),
          ],
        ]),
      );
}

/// Generated exercise thumbnail when there's no 3D GIF: the body silhouette (the side where the
/// exercise works most), cropped around its muscles, prime movers lit in the accent color and helpers
/// dimmer. Never a photo.
class ExerciseMuscleThumb extends ConsumerWidget {
  const ExerciseMuscleThumb({super.key, required this.targets, this.size = 56});
  final MuscleTargets targets;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final map = ref.watch(bodyMapProvider).value;
    return Container(
      width: size,
      height: size,
      color: AppColors.surfaceHigh,
      child: map == null ? null : CustomPaint(painter: _ExerciseThumbPainter(map, targets)),
    );
  }
}

class _ExerciseThumbPainter extends CustomPainter {
  _ExerciseThumbPainter(this.map, this.targets) : super(repaint: Listenable.merge([map.front.light, map.back.light]));
  final BodyMap map;
  final MuscleTargets targets;

  @override
  void paint(Canvas canvas, Size size) {
    double weightOn(BodyView v) => targets.weights.entries.where((e) => v.muscles.contains(e.key) && map.viewFor(e.key) == v).fold(0.0, (a, e) => a + e.value);
    final view = weightOn(map.back) > weightOn(map.front) ? map.back : map.front;
    Rect? target;
    for (final e in targets.weights.entries) {
      if (e.value < MuscleTargets.primaryThreshold) continue;
      final b = view.boundsOf(e.key);
      if (b != null) target = target == null ? b : target.expandToInclude(b);
    }
    target ??= view.bounds;
    final side = math.max(view.bounds.height / 2.6, math.max(target.width, target.height) * 1.35);
    final win = Rect.fromCenter(center: target.center, width: side, height: side);
    final s = size.width / side;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(-win.left * s, -win.top * s);
    canvas.scale(s);
    canvas.drawPath(view.outline, Paint()..color = AppColors.bodyBase);
    for (final p in view.parts) {
      final m = p.muscle;
      final w = m == null ? 0.0 : targets.weightFor(m);
      final c = m == null
          ? AppColors.surfaceTop
          : w >= MuscleTargets.primaryThreshold
              ? AppColors.accent
              : (w > 0 ? AppColors.accent.withValues(alpha: 0.45) : AppColors.unranked);
      canvas.drawPath(p.path, Paint()..color = c);
    }
    paintBodyLight(canvas, view);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ExerciseThumbPainter old) => old.targets != targets;
}

/// Front and back figures of one exercise: the prime movers in a strong colour, the helpers in a lighter one (legend underneath).
class ExerciseBodyFigures extends ConsumerWidget {
  const ExerciseBodyFigures({super.key, required this.targets});
  final MuscleTargets targets;

  static Color get primaryColor => AppColors.accent;
  static Color get secondaryColor => Color.alphaBlend(AppColors.accent.withValues(alpha: 0.42), AppColors.unranked);

  Color colorFor(Muscle m) {
    final w = targets.weightFor(m);
    return w >= MuscleTargets.primaryThreshold ? primaryColor : (w > 0 ? secondaryColor : AppColors.unranked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final map = ref.watch(bodyMapProvider);
    final label = AppType.label.copyWith(fontSize: 12, color: AppColors.textTertiary);
    return map.when(
      loading: () => const AspectRatio(aspectRatio: 1.4, child: SizedBox()),
      error: (e, _) => Text('Body map failed to load: $e'),
      data: (m) {
        Widget side(BodyView v, String key, String title) => Expanded(
              child: Column(children: [
                _ViewCanvas(key: ValueKey(key), view: v, fill: (m) => (colorFor(m), colorFor(m)), selected: null, onTap: (_) {}),
                const SizedBox(height: 6),
                Text(title, style: label),
              ]),
            );
        Widget dot(Color c, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(text, style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
            ]);
        return Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            side(m.front, 'exercise-body-front', 'Front'),
            const SizedBox(width: 12),
            side(m.back, 'exercise-body-back', 'Back'),
          ]),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            dot(primaryColor, 'Primary'),
            const SizedBox(width: 20),
            dot(secondaryColor, 'Secondary'),
          ]),
        ]);
      },
    );
  }
}

/// Front and back with every muscle as hot as it was worked ([heat] 0–1): cold at first, then the heat comes up from the most worked
/// muscles to the least, once. The end of a workout.
class HeatFigures extends ConsumerStatefulWidget {
  const HeatFigures({super.key, required this.heat, required this.height});
  final Map<Muscle, double> heat;
  final double height;

  @override
  ConsumerState<HeatFigures> createState() => _HeatFiguresState();
}

class _HeatFiguresState extends ConsumerState<HeatFigures> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    reduceMotion(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  (Color, Color) _fill(Muscle m) {
    final h = widget.heat[m] ?? 0;
    if (h < 0.12) return (AppColors.unranked, AppColors.unranked);
    // The hottest first; each takes 0.45 of the time, overshooting a little like metal that glows and settles.
    final v = ((_c.value - 0.15 - (1 - h) * 0.4) / 0.45).clamp(0.0, 1.0);
    final on = Curves.easeOutCubic.transform(v) * (0.35 + 0.65 * h);
    final flash = v > 0 && v < 1 ? (1 - (2 * v - 1).abs()) * 0.35 * h : 0.0;
    final c = Color.lerp(Color.lerp(AppColors.unranked, AppColors.primary, on)!, AppColors.textPrimary, flash)!;
    return (c, c);
  }

  @override
  Widget build(BuildContext context) {
    final map = ref.watch(bodyMapProvider).value;
    return Semantics(
      label: 'Muscles worked',
      child: SizedBox(
        height: widget.height,
        child: map == null
            ? null
            : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final v in [map.front, map.back]) Flexible(child: IgnorePointer(child: _ViewCanvas(view: v, fill: _fill, selected: null, onTap: (_) {}, repaint: _c))),
              ]),
      ),
    );
  }
}
