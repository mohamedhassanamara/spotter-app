import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/ui/ui.dart';
import '../domain/cardio_run.dart';
import '../domain/plan_models.dart';

export 'machine_icon.dart';

/// "1:05", "12:30", "1:02:00".
String clockText(int seconds) {
  final s = math.max(0, seconds), h = s ~/ 3600, m = s % 3600 ~/ 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s % 60)}' : '$m:${two(s % 60)}';
}

/// "45 s", "2 min", "2:30 min".
String shortTime(int seconds) => seconds < 60 ? '$seconds s' : seconds % 60 == 0 ? '${seconds ~/ 60} min' : '${clockText(seconds)} min';

/// The shape of a session, drawn like the profile of a course: the line climbs where it gets harder and dips where you recover, in the colour
/// of the zone, with the minutes under the parts that have room for them. [position] (seconds) puts you on it: the way behind is lit, the way
/// ahead is faint. Without it all of it is lit.
class SessionShape extends StatelessWidget {
  const SessionShape({super.key, required this.steps, this.position, this.height = 72});
  final List<RunStep> steps;
  final int? position;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'The shape of the session, ${steps.length} parts',
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _ShapePainter(steps, position, AppColors.textPrimary, AppColors.background, AppType.bodyS.copyWith(fontSize: 11, fontWeight: FontWeight.w600, fontFeatures: AppType.tabular), MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3)),
            ),
          ),
        ),
      );
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.steps, this.position, this.mark, this.ground, this.label, this.scaler);
  final List<RunStep> steps;
  final int? position;
  final Color mark, ground;
  final TextStyle label;
  final TextScaler scaler;

  static const _dot = 6.0, _rise = <double>[0.24, 0.52, 0.68, 0.84, 1];

  @override
  void paint(Canvas canvas, Size size) {
    final total = steps.fold(0, (a, s) => a + s.seconds);
    if (total == 0 || size.width <= 0) return;
    final top = _dot + 3, room = size.height - top;
    double rise(RunStep s) => _rise[(s.zone - 1).clamp(0, 4)];
    // An easy session stays lower than a hard one, but does not leave half the picture empty.
    final lift = math.max(1.0, 0.74 / steps.map(rise).reduce(math.max));
    double y(RunStep s) => top + room * (1 - rise(s) * (s.zone == 1 ? 1 : lift));
    final edges = <double>[0];
    for (final s in steps) {
      edges.add(edges.last + s.seconds / total * size.width);
    }
    // Half the width of the slope between two parts. It is short, so every part is level for as long as it lasts and the line turns on the second
    // the clock does; a wide one melts short intervals into waves nobody can follow.
    final slopes = [
      for (var i = 0; i + 1 < steps.length; i++) math.min(2.5, math.min(edges[i + 1] - edges[i], edges[i + 2] - edges[i + 1]) * 0.16),
    ];

    final line = Path()..moveTo(0, y(steps.first));
    final colors = <Color>[AppColors.zone(steps.first.zone)], stops = <double>[0];
    for (final (i, d) in slopes.indexed) {
      final x = edges[i + 1], a = y(steps[i]), b = y(steps[i + 1]);
      line
        ..lineTo(x - d, a)
        ..cubicTo(x, a, x, b, x + d, b);
      colors.addAll([AppColors.zone(steps[i].zone), AppColors.zone(steps[i + 1].zone)]);
      stops.addAll([(x - d) / size.width, (x + d) / size.width]);
    }
    line.lineTo(size.width, y(steps.last));
    colors.add(AppColors.zone(steps.last.zone));
    stops.add(1);

    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final all = Offset.zero & size;
    final across = LinearGradient(colors: colors, stops: stops).createShader(all);
    final head = position == null ? null : (position! / total).clamp(0.0, 1.0) * size.width;

    void part(Rect clip, double strength) {
      if (clip.width <= 0) return;
      canvas
        ..save()
        ..clipRect(clip)
        ..saveLayer(clip, Paint())
        ..drawPath(area, Paint()..shader = across)
        ..drawRect(
          all,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [mark.withValues(alpha: 0.6 * strength), mark.withValues(alpha: 0.08 * strength)]).createShader(all),
        )
        ..restore()
        ..drawPath(
          line,
          Paint()
            ..shader = across
            ..colorFilter = ColorFilter.mode(mark.withValues(alpha: strength < 1 ? 0.6 : 1), BlendMode.modulate)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 3,
        )
        ..restore();
    }

    if (head != null) {
      // The part under way stands out from the ones around it.
      final i = _indexAt(head, edges), at = Rect.fromLTRB(edges[i], y(steps[i]), edges[i + 1], size.height);
      canvas.drawRRect(
        RRect.fromRectAndCorners(at, topLeft: const Radius.circular(3), topRight: const Radius.circular(3)),
        Paint()..color = AppColors.zone(steps[i].zone).withValues(alpha: 0.32),
      );
    }

    if (head == null) {
      part(Rect.fromLTRB(0, 0, size.width, size.height), 1);
    } else {
      part(Rect.fromLTRB(head, 0, size.width, size.height), 0.45);
      part(Rect.fromLTRB(0, 0, head, size.height), 1);
    }

    for (final (i, s) in steps.indexed) {
      final text = TextPainter(
        text: TextSpan(text: shortTime(s.seconds), style: label.copyWith(color: mark.withValues(alpha: head != null && edges[i + 1] <= head ? 0.5 : 0.85))),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = edges[i + 1] - edges[i];
      if (text.width + 14 <= w && text.height + 8 <= size.height - y(s)) {
        text.paint(canvas, Offset(edges[i] + (w - text.width) / 2, size.height - text.height - 3));
      }
      text.dispose();
    }

    if (head == null) return;
    for (final m in line.computeMetrics()) {
      // The line only ever goes right, so its length can be searched for the place above [head].
      var low = 0.0, high = m.length;
      for (var i = 0; i < 24; i++) {
        final mid = (low + high) / 2;
        (m.getTangentForOffset(mid)?.position.dx ?? 0) < head ? low = mid : high = mid;
      }
      final at = m.getTangentForOffset(low)?.position;
      if (at == null) break;
      final c = Offset(at.dx.clamp(_dot + 1, math.max(_dot + 1, size.width - _dot - 1)), at.dy), zone = Color.lerp(AppColors.zone(steps[_indexAt(head, edges)].zone), mark, 0.1)!;
      canvas
        ..drawCircle(c, _dot + 5, Paint()..color = zone.withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5))
        ..drawCircle(c, _dot + 1.5, Paint()..color = ground)
        ..drawCircle(c, _dot - 0.5, Paint()..color = mark);
      break;
    }
  }

  int _indexAt(double x, List<double> edges) {
    for (var i = 0; i < steps.length; i++) {
      if (x < edges[i + 1]) return i;
    }
    return steps.length - 1;
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.position != position || old.steps != steps || old.mark != mark || old.ground != ground || old.scaler != scaler;
}

/// The heart rate against the step's range: the range is the bright part in the middle, the dot is where the heart is.
class RangeGauge extends StatelessWidget {
  const RangeGauge({super.key, required this.step, required this.bpm});
  final RunStep step;
  final int? bpm;

  @override
  Widget build(BuildContext context) {
    final low = step.low!, high = step.high!, room = math.max(12, high - low);
    final from = low - room, span = room * 2 + (high - low);
    final color = AppColors.zone(step.zone), at = bpm == null ? null : ((bpm! - from) / span).clamp(0.02, 0.98);
    return SizedBox(
      height: 26,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 0, right: 0, top: 9, height: 8, child: DecoratedBox(decoration: BoxDecoration(color: AppColors.surfaceTop, borderRadius: BorderRadius.circular(4)))),
          Positioned(
            left: w * (low - from) / span,
            width: w * (high - low) / span,
            top: 7,
            height: 12,
            child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6))),
          ),
          if (at != null)
            AnimatedPositioned(
              duration: motion(context, Motion.slow),
              curve: Curves.easeInOut,
              left: w * at - 11,
              top: 2,
              width: 22,
              height: 22,
              child: DecoratedBox(decoration: BoxDecoration(color: AppColors.textPrimary, shape: BoxShape.circle, border: Border.all(color: AppColors.background, width: 4))),
            ),
        ]);
      }),
    );
  }
}

/// Builds again four times a second while [run] moves, with the time it is.
class RunClock extends ConsumerStatefulWidget {
  const RunClock({super.key, required this.run, required this.builder});
  final CardioRun run;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  ConsumerState<RunClock> createState() => _RunClockState();
}

class _RunClockState extends ConsumerState<RunClock> {
  Timer? _tick;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _set();
  }

  @override
  void didUpdateWidget(RunClock old) {
    super.didUpdateWidget(old);
    _set();
  }

  /// Nothing ticks behind another tab or while paused.
  void _set() {
    final on = !widget.run.isPaused && TickerMode.valuesOf(context).enabled;
    if (on == (_tick != null)) return;
    _tick?.cancel();
    _tick = on ? Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {})) : null;
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, ref.read(clockProvider)());
}

/// "week 3", "weeks 4–8".
String weeksText(PlanPhase p) => p.weeks == 1 ? 'Week ${p.firstWeek}' : 'Weeks ${p.firstWeek}–${p.lastWeek}';

/// The phases of a plan side by side, each as long as it lasts; [week] marks where it is.
class PhaseBar extends StatelessWidget {
  const PhaseBar({super.key, required this.phases, required this.weeks, this.week, this.picked, this.onPick});
  final List<PlanPhase> phases;
  final int weeks;
  final int? week;

  /// With [onPick] every part carries its name and can be tapped; [picked] is the one being explained.
  final PlanPhase? picked;
  final ValueChanged<PlanPhase>? onPick;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, p) in phases.indexed) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(flex: p.weeks, child: onPick == null ? _bar(i, p) : _named(context, i, p)),
        ],
      ]);

  Widget _bar(int i, PlanPhase p) => SProgressBar(
        value: week == null ? 1 : ((week! - p.firstWeek) / p.weeks).clamp(0.0, 1.0),
        height: 10,
        color: AppColors.primary.withValues(alpha: week == null ? 0.45 + 0.55 * (i + 1) / phases.length : 1),
        semanticLabel: p.name,
      );

  Widget _named(BuildContext context, int i, PlanPhase p) {
    final on = p.name == picked?.name;
    return Pressable(
      key: ValueKey('phase-${p.name}'),
      semanticLabel: '${p.name}, ${weeksText(p)}',
      onTap: () => onPick!(p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _bar(i, p),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(p.name, maxLines: 1, style: AppType.body.copyWith(fontWeight: FontWeight.w700, color: on ? AppColors.ink(AppColors.primary) : context.tokens.textSecondary)),
        ),
      ]),
    );
  }
}
