import 'package:flutter/material.dart';

import '../domain/units.dart';
import '../haptics.dart';
import '../motion.dart';
import '../theme/app_theme.dart';

/// Half a barbell seen from the front, with [loaded] of [total] plates on it (fractions slide the next one in). The first plates are the
/// heavy ones, next to the collar, as on a real bar. Used wherever something is filled by effort: the first launch, a workout.
class LoadingBar extends StatelessWidget {
  const LoadingBar({super.key, required this.loaded, required this.total, this.height = 44, this.color, this.label});
  final int loaded;
  final int total;
  final double height;

  /// The plates' colour; null: heat.
  final Color? color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: label ?? '$loaded of $total',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: loaded.toDouble()),
          duration: motion(context, Motion.slow),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => RepaintBoundary(
            child: CustomPaint(painter: _BarPainter(value: v, total: total, plate: color ?? t.mint, bar: AppColors.outlineBright, slot: AppColors.outline, light: t.text)),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({required this.value, required this.total, required this.plate, required this.bar, required this.slot, required this.light});
  final double value;
  final int total;
  final Color plate, bar, slot, light;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2, w = size.width;
    final metal = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(bar, light, 0.35)!, bar, Color.lerp(bar, AppColors.black, 0.45)!])
          .createShader(Rect.fromLTWH(0, mid - 5, w, 10));
    // Shaft, collar, sleeve.
    final collar = w * 0.16;
    canvas.drawRRect(RRect.fromLTRBR(-8, mid - 2.5, collar, mid + 2.5, const Radius.circular(2)), metal);
    canvas.drawRRect(RRect.fromLTRBR(collar, mid - 8, collar + 7, mid + 8, const Radius.circular(2)), metal);
    canvas.drawRRect(RRect.fromLTRBR(collar + 7, mid - 4, w, mid + 4, const Radius.circular(3)), metal);
    if (total <= 0) return;
    // Plates share the sleeve: as thick as there is room for, never thicker than a real one looks.
    final room = w - collar - 7 - 14;
    final step = (room / total).clamp(3.0, 20.0);
    final thick = (step - 2).clamp(2.0, 16.0);
    for (var i = 0; i < total; i++) {
      final f = (value - i).clamp(0.0, 1.0);
      if (f <= 0) continue;
      final h = size.height * (1 - 0.5 * i / total.clamp(4, 1 << 20));
      final home = collar + 9 + i * step;
      final x = home + (1 - Curves.easeInCubic.transform(f)) * (w - home + 20);
      final r = RRect.fromLTRBR(x, mid - h / 2, x + thick, mid + h / 2, Radius.circular((thick / 2.6).clamp(1, 5)));
      canvas.drawRRect(
        r,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
            Color.lerp(plate, light, 0.45)!,
            plate,
            Color.lerp(plate, AppColors.black, 0.45)!,
          ], stops: const [0, 0.35, 1]).createShader(r.outerRect),
      );
      if (thick > 6) canvas.drawRect(Rect.fromLTRB(x + thick * 0.22, mid - h / 2 + 4, x + thick * 0.22 + 1, mid + h / 2 - 4), Paint()..color = light.withValues(alpha: 0.35));
    }
  }

  @override
  bool shouldRepaint(_BarPainter o) => o.value != value || o.total != total || o.plate != plate || o.bar != bar;
}

/// A ruler to set a weight with the thumb: the mark stays, the ruler moves under it, one tick of the wheel per step. In the unit of [Units].
class WeightRuler extends StatefulWidget {
  const WeightRuler({super.key, required this.kg, required this.onChanged, this.minKg = 30, this.maxKg = 220});
  final double kg;
  final ValueChanged<double> onChanged;
  final double minKg, maxKg;

  @override
  State<WeightRuler> createState() => _WeightRulerState();
}

class _WeightRulerState extends State<WeightRuler> {
  static const _gap = 11.0;
  late final ScrollController _c = ScrollController(initialScrollOffset: _offsetOf(widget.kg));
  late double _sent = widget.kg;

  /// Steps are half kilos or whole pounds.
  double get _step => Units.lb ? 1 : 0.5;
  double get _min => (Units.shown(widget.minKg) / _step).ceilToDouble() * _step;
  int get _count => ((Units.shown(widget.maxKg) - _min) / _step).floor() + 1;
  double _offsetOf(double kg) => (Units.shown(kg) - _min) / _step * _gap;

  @override
  void didUpdateWidget(WeightRuler old) {
    super.didUpdateWidget(old);
    // Changed from outside (typed, or read from Health): go there.
    if (widget.kg != _sent && _c.hasClients) {
      _sent = widget.kg;
      _c.jumpTo(_offsetOf(widget.kg));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool _moved(ScrollNotification n) {
    if (n is ScrollUpdateNotification) {
      final i = (_c.offset / _gap).round().clamp(0, _count - 1);
      final kg = Units.stored(_min + i * _step);
      if (kg != _sent) {
        _sent = kg;
        Haptics.select();
        widget.onChanged(kg);
      }
    } else if (n is ScrollEndNotification) {
      final to = ((_c.offset / _gap).round() * _gap).toDouble();
      if ((to - _c.offset).abs() > 0.5) Future.microtask(() => _c.hasClients ? _c.animateTo(to, duration: Motion.quick, curve: Motion.enter) : null);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      slider: true,
      label: 'Body weight',
      value: '${formatKg(widget.kg)} $unitLabel',
      increasedValue: formatKg(Units.stored(Units.shown(widget.kg) + _step)),
      decreasedValue: formatKg(Units.stored(Units.shown(widget.kg) - _step)),
      onIncrease: () => _c.jumpTo(_c.offset + _gap),
      onDecrease: () => _c.jumpTo(_c.offset - _gap),
      child: ExcludeSemantics(
        child: SizedBox(
          height: 84,
          child: LayoutBuilder(
            builder: (context, box) => Stack(alignment: Alignment.topCenter, children: [
              ShaderMask(
                shaderCallback: (r) => LinearGradient(colors: [AppColors.black.withValues(alpha: 0), AppColors.black, AppColors.black, AppColors.black.withValues(alpha: 0)], stops: const [0, 0.3, 0.7, 1]).createShader(r),
                blendMode: BlendMode.dstIn,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _moved,
                  child: ListView.builder(
                    key: const ValueKey('weight-ruler'),
                    controller: _c,
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.symmetric(horizontal: box.maxWidth / 2 - _gap / 2),
                    itemExtent: _gap,
                    itemCount: _count,
                    itemBuilder: (_, i) {
                      final v = _min + i * _step;
                      final ten = v % 10 == 0, five = v % 5 == 0;
                      return OverflowBox(
                        maxWidth: 48,
                        alignment: Alignment.topCenter,
                        child: Column(children: [
                          Container(width: 2, height: ten ? 40 : (five ? 28 : 16), decoration: BoxDecoration(color: ten ? t.textSecondary : AppColors.outlineBright, borderRadius: BorderRadius.circular(1))),
                          if (ten) Padding(padding: const EdgeInsets.only(top: 6), child: Text(v.toStringAsFixed(0), style: AppType.caption.copyWith(color: t.textSecondary))),
                        ]),
                      );
                    },
                  ),
                ),
              ),
              IgnorePointer(child: Container(width: 4, height: 52, decoration: BoxDecoration(color: t.action, borderRadius: BorderRadius.circular(2)))),
            ]),
          ),
        ),
      ),
    );
  }
}
