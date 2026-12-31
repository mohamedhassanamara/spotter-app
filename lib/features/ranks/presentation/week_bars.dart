import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/dates.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/game_ui.dart';
import '../domain/lift_trend.dart';

enum WeekMeasure {
  sets('Sets'),
  volume('Volume'),
  time('Time');

  const WeekMeasure(this.label);
  final String label;

  double of(WeekTotals w) => switch (this) { sets => w.sets.toDouble(), volume => w.volume, time => w.minutes.toDouble() };
  String text(double v) => switch (this) { sets => '${v.round()} sets', volume => formatVolume(v), time => formatDuration(Duration(minutes: v.round())) };
}

/// Training week by week: one bar per week, this week lit, a dashed line at the usual week. Tap or drag to read any of them.
class WeekBars extends StatefulWidget {
  const WeekBars({super.key, required this.weeks});
  final List<WeekTotals> weeks;

  @override
  State<WeekBars> createState() => _WeekBarsState();
}

class _WeekBarsState extends State<WeekBars> {
  WeekMeasure _measure = WeekMeasure.sets;
  int? _picked;

  void _pick(double dx, double width) {
    final i = (dx / width * widget.weeks.length).floor().clamp(0, widget.weeks.length - 1);
    if (i == _picked) return;
    Haptics.select();
    setState(() => _picked = i);
  }

  @override
  Widget build(BuildContext context) {
    final weeks = widget.weeks, m = _measure;
    final values = [for (final w in weeks) m.of(w)];
    // The usual week: the finished weeks since training started. This one is still going.
    final first = values.indexWhere((v) => v > 0);
    final done = first < 0 ? const <double>[] : values.sublist(first, values.length - 1);
    final usual = done.length < 2 ? null : done.reduce((a, b) => a + b) / done.length;
    final top = math.max(values.fold<double>(0, math.max), 1.0) * 1.06;
    final i = _picked ?? weeks.length - 1;
    final w = weeks[i];
    final fmt = DateFormat('d MMM');
    const height = 120.0;
    return GameCard(
      key: const ValueKey('week-bars'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i == weeks.length - 1 ? 'THIS WEEK' : '${fmt.format(w.start)} – ${fmt.format(addDays(w.start, 6))}'.toUpperCase(), style: AppType.label.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 2),
              RollingText(m.text(values[i]), textKey: const ValueKey('week-bars-value'), style: AppType.titleL),
            ]),
          ),
          Text('${w.sessions} session${w.sessions == 1 ? '' : 's'}', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, box) {
          return GestureDetector(
            key: const ValueKey('week-bars-plot'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _pick(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, box.maxWidth),
            child: SizedBox(
              height: height,
              child: Stack(clipBehavior: Clip.none, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final (n, v) in values.indexed)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: v / top),
                          duration: motion(context, Motion.slow),
                          curve: Motion.standard,
                          builder: (context, f, _) => Container(
                            // A week off is a thin line on the floor, not a hole.
                            height: math.max(3, height * f),
                            decoration: BoxDecoration(
                              color: v == 0 ? AppColors.surfaceTop : AppColors.primary.withValues(alpha: n == i ? 1 : 0.38),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
                if (usual != null)
                  AnimatedPositioned(
                    duration: motion(context, Motion.slow),
                    curve: Motion.standard,
                    left: 0,
                    right: 0,
                    bottom: height * usual / top,
                    height: 1.5,
                    child: IgnorePointer(child: CustomPaint(painter: _DashPainter(AppColors.textPrimary.withValues(alpha: 0.7)))),
                  ),
              ]),
            ),
          );
        }),
        const SizedBox(height: 6),
        Row(children: [
          Text(fmt.format(weeks.first.start), style: AppType.caption.copyWith(fontSize: 11, color: AppColors.textTertiary)),
          Expanded(
            child: Text(usual == null ? '' : '– –  usual week ${m.text(usual)}', textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(fontSize: 11, color: AppColors.textSecondary)),
          ),
          Text('Now', style: AppType.caption.copyWith(fontSize: 11, color: AppColors.textTertiary)),
        ]),
        const SizedBox(height: 10),
        SSegmented<WeekMeasure>(
          segments: [for (final x in WeekMeasure.values) SSegment(x, x.label, key: ValueKey('week-measure-${x.name}'))],
          selected: m,
          onChanged: (x) => setState(() => _measure = x),
        ),
      ]),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(math.min(size.width, x + 5), size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
