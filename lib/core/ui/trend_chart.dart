import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../haptics.dart';
import '../motion.dart';
import '../theme/app_theme.dart';

/// One point of a [TrendChart]: [x] in the chart's own unit (days since its start), [y] the value.
class TrendPoint {
  const TrendPoint(this.x, this.y);
  final double x, y;
}

/// A horizontal band behind the line (a rank tier): its range, its color and the label at its lower edge.
class TrendBand {
  const TrendBand({required this.from, required this.to, required this.color, required this.label});
  final double from, to;
  final Color color;
  final String label;
}

/// A label on an axis.
class TrendTick {
  const TrendTick(this.at, this.label, {this.color});
  final double at;
  final String label;
  final Color? color;
}

/// A moment worth seeing on the line (a rank-up): a small diamond on the point at [index], larger when [big].
class TrendMark {
  const TrendMark(this.index, this.color, {this.big = false});
  final int index;
  final Color color;
  final bool big;
}

/// Where the line is heading: a dashed line across the plot with its name on it.
class TrendGoal {
  const TrendGoal({required this.at, required this.label, required this.color});
  final double at;
  final String label;
  final Color color;
}

/// The app's line chart, drawn by hand so that it can feel alive:
///  * a smooth line that never overshoots its points, with a soft glow and an area that fades toward the axis;
///  * with [bands], the line takes the color of the band it is crossing (gold while in Gold) and each band is a quiet tint with
///    its name at its lower edge, with [yTicks] as faint steps inside them; without bands, hairline grid lines at the [yTicks];
///  * [marks] put a diamond on the points that matter and [goal] a dashed line where the next step is;
///  * it **draws itself** from left to right when it first appears; when its data or its range changes, the line and the scale **morph**
///    from what was on screen ([Motion.slow]), also in the middle of a previous morph;
///  * it answers the finger: a tap selects the nearest point, and a horizontal drag **scrubs** along the line with a haptic tick
///    on each point; a guide line drops from the selected point and [tooltipBuilder]'s card follows it, always inside the chart;
///  * the latest point is the one that stands out.
/// A tap anywhere outside the plot (or outside the chart) clears the selection. Under Reduce Motion nothing animates.
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.points,
    required this.minY,
    required this.maxY,
    required this.spanX,
    this.bands = const [],
    this.yTicks = const [],
    this.xTicks = const [],
    this.marks = const [],
    this.goal,
    this._color,
    this._accent,
    this.labelColumn = 56,
    this.axisHeight = 26,
    this.inset = 24,
    this.plotKey,
    this.tooltipBuilder,
    this.tooltipSize = const Size(150, 72),
    this.tooltipKey,
  });

  final List<TrendPoint> points;
  final double minY, maxY;

  /// The x range is 0 … [spanX] (the plot adds [inset] pixels of air on both sides).
  final double spanX;
  final List<TrendBand> bands;
  final List<TrendTick> yTicks, xTicks;
  final List<TrendMark> marks;
  final TrendGoal? goal;

  /// The line's color when there are no bands.
  final Color? _color;
  Color get color => _color ?? AppColors.primary;

  /// The ring of the selected point and the guide line.
  final Color? _accent;
  Color get accent => _accent ?? AppColors.primary;
  final double labelColumn, axisHeight, inset;

  /// Key of the tappable plot (tests).
  final Key? plotKey;
  final Widget Function(BuildContext context, int index)? tooltipBuilder;
  final Size tooltipSize;
  final Key? tooltipKey;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> with TickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(vsync: this, duration: Motion.emphasized);

  /// 0 → 1: from [_from] to the widget's data.
  late final AnimationController _morph = AnimationController(vsync: this, duration: Motion.slow, value: 1);
  _Shown? _from;
  int? _selected;
  bool _started = false;

  /// What makes it another line. A hair's difference in a value (ranks worked out again a minute later) is not one: it is drawn without a show.
  String _signature(TrendChart w) {
    String n(double v) => v.toStringAsFixed(2);
    return '${w.points.length}|${n(w.spanX)}|${n(w.minY)}|${n(w.maxY)}|${w.points.isEmpty ? '' : '${n(w.points.first.x)},${n(w.points.first.y)},${n(w.points.last.x)},${n(w.points.last.y)}'}';
  }

  @override
  void initState() {
    super.initState();
    _draw.value = 0; // created now, never in dispose()
    _morph.value = 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _play();
    }
  }

  @override
  void didUpdateWidget(TrendChart old) {
    super.didUpdateWidget(old);
    if (_signature(old) != _signature(widget)) {
      _selected = null;
      if (old.points.isEmpty || reduceMotion(context)) {
        _from = null;
        _morph.value = 1;
        _play();
      } else {
        _from = _shown(old);
        _morph.forward(from: 0);
      }
    }
  }

  /// What is on screen for [w] at this moment of the morph. A point slides up or down from where the line was at its place.
  _Shown _shown(TrendChart w) {
    final from = _from;
    final t = Motion.standard.transform(_morph.value);
    if (from == null || t >= 1) return _Shown(w.points, w.minY, w.maxY, w.spanX);
    double at(double part) {
      final x = part * from.spanX, p = from.points;
      if (x <= p.first.x) return p.first.y;
      for (var i = 1; i < p.length; i++) {
        if (x <= p[i].x) return ui.lerpDouble(p[i - 1].y, p[i].y, p[i].x == p[i - 1].x ? 1 : (x - p[i - 1].x) / (p[i].x - p[i - 1].x))!;
      }
      return p.last.y;
    }

    return _Shown(
      [for (final p in w.points) TrendPoint(p.x, ui.lerpDouble(at(w.spanX <= 0 ? 0.5 : p.x / w.spanX), p.y, t)!)],
      ui.lerpDouble(from.minY, w.minY, t)!,
      ui.lerpDouble(from.maxY, w.maxY, t)!,
      w.spanX,
    );
  }

  void _play() {
    if (reduceMotion(context)) {
      _draw.value = 1;
    } else {
      _draw.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _morph.dispose();
    super.dispose();
  }

  void _select(int? i) {
    if (i == _selected) return;
    if (i != null) Haptics.select();
    setState(() => _selected = i);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _morph, builder: (context, _) => _chart(context));

  Widget _chart(BuildContext context) {
    final w0 = widget;
    final shown = _shown(w0);
    // The labels of the new scale come in with it.
    final labels = Curves.easeIn.transform(_morph.value);
    final selected = _selected != null && _selected! < w0.points.length ? _selected : null;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final geo = _Geometry(size: Size(w, h), labelColumn: w0.labelColumn, axisHeight: w0.axisHeight, inset: w0.inset, spanX: shown.spanX, minY: shown.minY, maxY: shown.maxY);
      final pixels = [for (final p in shown.points) geo.pixel(p)];

      int nearest(double dx) {
        var best = 0;
        var bestD = double.infinity;
        for (var i = 0; i < pixels.length; i++) {
          final d = (pixels[i].dx - dx).abs();
          if (d < bestD) {
            bestD = d;
            best = i;
          }
        }
        return best;
      }

      /// Taps on the plot snap to the nearest point; anywhere else on the chart (labels, margins) dismisses.
      void onTap(Offset p) {
        final inPlot = p.dx >= geo.plotLeft - w0.inset && p.dx <= geo.plotRight && p.dy >= geo.plotTop && p.dy <= geo.plotBottom + 8;
        _select(inPlot && pixels.isNotEmpty ? nearest(p.dx) : null);
      }

      Widget? tooltip;
      if (selected != null && w0.tooltipBuilder != null) {
        final at = pixels[selected];
        // The card grows with the reader's text size.
        final size = w0.tooltipSize * math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
        final left = (at.dx - size.width / 2).clamp(0.0, math.max(0.0, w - size.width)).toDouble();
        final above = at.dy - size.height - 14;
        final top = above >= 0 ? above : math.min(at.dy + 14, h - size.height);
        tooltip = AnimatedPositioned(
          // The card glides to the next point while scrubbing.
          duration: motion(context, const Duration(milliseconds: 120)),
          curve: Motion.enter,
          left: left,
          top: top,
          width: size.width,
          height: size.height,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {}, // a tap on the tooltip keeps it
            child: Container(
              key: w0.tooltipKey,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surfaceTop,
                borderRadius: BorderRadius.circular(Radii.chip),
                border: Border.all(color: AppColors.outlineBright),
                boxShadow: context.tokens.tabBarShadow,
              ),
              child: w0.tooltipBuilder!(context, selected),
            ),
          ),
        );
      }

      final labelStyle = AppType.caption.copyWith(fontSize: 11, color: AppColors.textSecondary, fontFeatures: AppType.tabular);
      return TapRegion(
        onTapOutside: (_) => _select(null),
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: GestureDetector(
              key: w0.plotKey,
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => onTap(d.localPosition),
              // Scrubbing: only horizontal drags are claimed, the page still scrolls vertically.
              onHorizontalDragStart: (d) => onTap(d.localPosition),
              onHorizontalDragUpdate: (d) {
                if (pixels.isNotEmpty) _select(nearest(d.localPosition.dx));
              },
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _TrendPainter(geo: geo, pixels: pixels, bands: w0.bands, yTicks: w0.yTicks, color: w0.color, accent: w0.accent, selected: selected, draw: _draw, marks: _morph.value >= 1 ? w0.marks : const [], goal: w0.goal),
                    ),
                  ),
                ),
                // Band names at the lower edge of their band, right-aligned in the label column, in the band's color.
                for (final b in w0.bands)
                  if (b.label.isNotEmpty && b.from >= w0.minY - 0.001 && b.from < w0.maxY)
                    Positioned(
                      left: 0,
                      width: w0.labelColumn - 8,
                      top: (geo.y(b.from) - 8).clamp(0.0, math.max(0.0, geo.plotBottom - 16)),
                      height: 16,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(b.label, maxLines: 1, softWrap: false, style: labelStyle.copyWith(color: b.color, fontWeight: FontWeight.w700)),
                      ),
                    ),
                for (final t in w0.yTicks)
                  // Named bands say where the line is; then the ticks are only lines.
                  if (t.label.isNotEmpty && w0.bands.every((b) => b.label.isEmpty))
                    Positioned(
                      left: 0,
                      width: w0.labelColumn - 8,
                      top: (geo.y(t.at) - 8).clamp(0.0, math.max(0.0, geo.plotBottom - 16)),
                      height: 16,
                      child: Align(alignment: Alignment.centerRight, child: Opacity(opacity: labels, child: Text(t.label, maxLines: 1, softWrap: false, style: t.color == null ? labelStyle : labelStyle.copyWith(color: t.color, fontWeight: FontWeight.w700)))),
                    ),
                if (w0.goal case final g? when g.at < w0.maxY && g.at > w0.minY)
                  Positioned(
                    left: geo.plotLeft + 10,
                    top: geo.y(g.at) - 3 - MediaQuery.textScalerOf(context).scale(14),
                    child: Opacity(opacity: labels, child: Text(g.label, maxLines: 1, softWrap: false, style: labelStyle.copyWith(color: g.color, fontWeight: FontWeight.w700))),
                  ),
                for (final t in w0.xTicks)
                  Positioned(
                    // Centered on its date, but never past the chart's edges.
                    left: (geo.x(t.at) - 32).clamp(geo.plotLeft - 8, math.max(geo.plotLeft - 8, w - 64)),
                    width: 64,
                    top: geo.plotBottom + 7,
                    child: Center(child: Opacity(opacity: labels, child: Text(t.label, maxLines: 1, softWrap: false, style: labelStyle))),
                  ),
              ]),
            ),
          ),
          ?tooltip,
        ]),
      );
    });
  }
}

/// The data and scale on screen at one moment.
class _Shown {
  const _Shown(this.points, this.minY, this.maxY, this.spanX);
  final List<TrendPoint> points;
  final double minY, maxY, spanX;
}

/// Where things are: the plot is the area right of the label column and above the x axis, with [inset] pixels of air on both
/// sides so the first and last points (and their rings) are never cut.
class _Geometry {
  const _Geometry({required this.size, required this.labelColumn, required this.axisHeight, required this.inset, required this.spanX, required this.minY, required this.maxY});
  final Size size;
  final double labelColumn, axisHeight, inset, spanX, minY, maxY;

  double get plotLeft => labelColumn;
  double get plotRight => size.width;
  double get plotTop => 0;
  double get plotBottom => size.height - axisHeight;
  double get _usable => math.max(1.0, plotRight - plotLeft - 2 * inset);

  double x(double v) => plotLeft + inset + (spanX <= 0 ? 0.5 : v / spanX) * _usable;
  double y(double v) => plotTop + (1 - (v - minY) / (maxY - minY)) * (plotBottom - plotTop);
  Offset pixel(TrendPoint p) => Offset(x(p.x), y(p.y));
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({required this.geo, required this.pixels, required this.bands, required this.yTicks, required this.color, required this.accent, required this.selected, required this.draw, required this.marks, required this.goal}) : super(repaint: draw);
  final _Geometry geo;
  final List<Offset> pixels;
  final List<TrendBand> bands;
  final List<TrendTick> yTicks;
  final Color color, accent;
  final int? selected;
  final Animation<double> draw;
  final List<TrendMark> marks;
  final TrendGoal? goal;

  /// A smooth curve through the points that never rises above or dips below them between two points (monotone cubic).
  Path _curve() {
    final p = pixels;
    final path = Path()..moveTo(p.first.dx, p.first.dy);
    if (p.length == 2) return path..lineTo(p[1].dx, p[1].dy);
    final n = p.length;
    final d = [for (var i = 0; i < n - 1; i++) (p[i + 1].dx - p[i].dx).abs() < 1e-6 ? 0.0 : (p[i + 1].dy - p[i].dy) / (p[i + 1].dx - p[i].dx)];
    final m = List<double>.filled(n, 0);
    m[0] = d[0];
    m[n - 1] = d[n - 2];
    for (var i = 1; i < n - 1; i++) {
      m[i] = d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2;
    }
    for (var i = 0; i < n - 1; i++) {
      if (d[i] == 0) {
        m[i] = 0;
        m[i + 1] = 0;
        continue;
      }
      final a = m[i] / d[i], b = m[i + 1] / d[i];
      final s = a * a + b * b;
      if (s > 9) {
        final t = 3 / math.sqrt(s);
        m[i] = t * a * d[i];
        m[i + 1] = t * b * d[i];
      }
    }
    for (var i = 0; i < n - 1; i++) {
      final dx = (p[i + 1].dx - p[i].dx) / 3;
      path.cubicTo(p[i].dx + dx, p[i].dy + m[i] * dx, p[i + 1].dx - dx, p[i + 1].dy - m[i + 1] * dx, p[i + 1].dx, p[i + 1].dy);
    }
    return path;
  }

  /// The line's paint: one color, or (with bands) the color of the band the line is in, blending over a short distance at each
  /// boundary.
  /// With [fade] it is the area's paint: the same colors, thinning out toward the axis.
  Shader _lineShader({bool fade = false}) {
    final top = geo.plotTop, bottom = geo.plotBottom;
    if (bands.isEmpty) {
      return ui.Gradient.linear(Offset(geo.plotLeft, 0), Offset(geo.plotRight, 0), [Color.lerp(color, AppColors.background, 0.35)!, color]);
    }
    final sorted = [...bands]..sort((a, b) => b.from.compareTo(a.from)); // top of the chart first
    final colors = <Color>[], stops = <double>[];
    const blend = 0.03;
    for (final b in sorted) {
      final from = ((geo.y(b.to) - top) / (bottom - top)).clamp(0.0, 1.0), to = ((geo.y(b.from) - top) / (bottom - top)).clamp(0.0, 1.0);
      if (to <= from) continue;
      final a = math.min(to, from + blend), z = math.max(from, to - blend);
      colors
        ..add(fade ? b.color.withValues(alpha: 0.34 * (1 - a)) : b.color)
        ..add(fade ? b.color.withValues(alpha: 0.34 * (1 - z)) : b.color);
      stops
        ..add(a)
        ..add(z);
    }
    if (colors.isEmpty) return ui.Gradient.linear(Offset(0, top), Offset(0, bottom), [color, color]);
    return ui.Gradient.linear(Offset(0, top), Offset(0, bottom), colors, stops);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final left = geo.plotLeft, right = geo.plotRight, top = geo.plotTop, bottom = geo.plotBottom;
    final plot = Rect.fromLTRB(left, top, right, bottom);
    final t = Motion.standard.transform(draw.value);

    // The plot's floor: a rounded, slightly darker well.
    final well = RRect.fromRectAndRadius(plot, const Radius.circular(14));
    canvas.save();
    canvas.clipRRect(well);
    canvas.drawRect(plot, Paint()..color = AppColors.background.withValues(alpha: 0.35));
    for (final b in bands) {
      final y1 = geo.y(b.to).clamp(top, bottom), y2 = geo.y(b.from).clamp(top, bottom);
      if (y2 <= y1) continue;
      final r = Rect.fromLTRB(left, y1, right, y2);
      // A tint that is strongest at the band's floor: the bands read as steps of a ladder.
      canvas.drawRect(r, Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [b.color.withValues(alpha: 0.03), b.color.withValues(alpha: 0.13)]));
      canvas.drawLine(Offset(left, y2), Offset(right, y2), Paint()..color = b.color.withValues(alpha: 0.32)..strokeWidth = 1);
    }
    {
      final grid = Paint()
        ..color = bands.isEmpty ? AppColors.outline : AppColors.textPrimary.withValues(alpha: 0.09)
        ..strokeWidth = 1;
      for (final tick in yTicks) {
        final y = geo.y(tick.at);
        if (y > top + 1 && y < bottom - 1) canvas.drawLine(Offset(left, y), Offset(right, y), grid);
      }
    }
    final g = goal;
    if (g != null) {
      final y = geo.y(g.at);
      final dash = Paint()
        ..color = g.color.withValues(alpha: 0.75)
        ..strokeWidth = 1.4;
      if (y > top && y < bottom) {
        for (var x = left; x < right; x += 9) {
          canvas.drawLine(Offset(x, y), Offset(math.min(right, x + 5), y), dash);
        }
      }
    }
    canvas.restore();
    if (pixels.isEmpty) return;

    final shader = _lineShader();
    if (pixels.length == 1) {
      canvas.drawCircle(pixels.first, 5 * t, Paint()..shader = shader);
      return;
    }

    final full = _curve();
    final metric = full.computeMetrics().first;
    final drawn = t >= 1 ? full : metric.extractPath(0, metric.length * t);
    final head = t >= 1 ? pixels.last : (metric.getTangentForOffset(metric.length * t)?.position ?? pixels.last);

    // The area under the line, revealed with it.
    canvas.save();
    canvas.clipRRect(well);
    canvas.clipRect(Rect.fromLTRB(left, top, head.dx, bottom));
    final area = Path.from(full)
      ..lineTo(pixels.last.dx, bottom)
      ..lineTo(pixels.first.dx, bottom)
      ..close();
    canvas.drawPath(area, Paint()..shader = bands.isEmpty ? ui.Gradient.linear(Offset(0, top), Offset(0, bottom), [color.withValues(alpha: 0.22), color.withValues(alpha: 0)]) : _lineShader(fade: true));
    canvas.restore();

    // Glow, then the line.
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
        ..color = AppColors.textPrimary.withValues(alpha: 0.45),
    );
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = shader,
    );

    // Points: small hollow marks when there are few enough to count; each appears as the line reaches it.
    if (pixels.length <= 16 && marks.isEmpty) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..shader = shader;
      final hole = Paint()..color = AppColors.surface;
      for (var i = 0; i < pixels.length - 1; i++) {
        if (pixels[i].dx > head.dx + 0.5 || i == selected) continue;
        canvas.drawCircle(pixels[i], 3, hole);
        canvas.drawCircle(pixels[i], 3, ring);
      }
    }

    // The moments that matter, each as the line reaches it: a diamond cut out of the line.
    for (final m in marks) {
      if (m.index >= pixels.length || m.index == selected || pixels[m.index].dx > head.dx + 0.5) continue;
      final p = pixels[m.index], r = m.big ? 7.5 : 4.5;
      final gem = Path()
        ..moveTo(p.dx, p.dy - r)
        ..lineTo(p.dx + r * 0.8, p.dy)
        ..lineTo(p.dx, p.dy + r)
        ..lineTo(p.dx - r * 0.8, p.dy)
        ..close();
      canvas.drawPath(gem, Paint()..color = AppColors.surface..style = PaintingStyle.stroke..strokeWidth = 4..strokeJoin = StrokeJoin.round);
      canvas.drawPath(gem, Paint()..color = m.color);
      if (m.big) canvas.drawPath(gem, Paint()..color = AppColors.textPrimary..style = PaintingStyle.stroke..strokeWidth = 1.4..strokeJoin = StrokeJoin.round);
    }

    // The latest point: a solid dot in a soft halo, once the line has arrived.
    final arrived = ((t - 0.85) / 0.15).clamp(0.0, 1.0);
    if (arrived > 0 && selected != pixels.length - 1) {
      final last = pixels.last;
      canvas.drawCircle(last, 10 * arrived, Paint()..shader = ui.Gradient.radial(last, 10, [AppColors.textPrimary.withValues(alpha: 0.28), AppColors.textPrimary.withValues(alpha: 0)]));
      canvas.drawCircle(last, 5 * arrived, Paint()..shader = shader);
      canvas.drawCircle(last, 2 * arrived, Paint()..color = AppColors.textPrimary);
    }

    // The selected point: a guide line down to the axis and a ringed dot.
    final sel = selected;
    if (sel != null && sel < pixels.length) {
      final p = pixels[sel];
      canvas.drawLine(
        Offset(p.dx, top + 4),
        Offset(p.dx, bottom),
        Paint()
          ..strokeWidth = 1.2
          ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, bottom), [accent.withValues(alpha: 0), accent.withValues(alpha: 0.7), accent.withValues(alpha: 0.15)], const [0, 0.35, 1]),
      );
      canvas.drawCircle(p, 11, Paint()..color = accent.withValues(alpha: 0.2));
      canvas.drawCircle(p, 6.5, Paint()..color = AppColors.textPrimary);
      canvas.drawCircle(
        p,
        6.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = accent,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.selected != selected || old.marks.length != marks.length || old.goal?.at != goal?.at || old.pixels.length != pixels.length || old.geo.size != geo.size || old.color != color || old.bands.length != bands.length || !_same(old.pixels, pixels);

  static bool _same(List<Offset> a, List<Offset> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
