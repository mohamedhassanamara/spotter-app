import 'package:flutter/material.dart';

import '../../features/coach/domain/suggestion_engine.dart' show formatKg;
import 'ui.dart';

/// Body weight on a ruler that slides under a fixed mark, in half kilos.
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

  static const _step = 0.5;
  double get _min => (widget.minKg / _step).ceilToDouble() * _step;
  int get _count => ((widget.maxKg - _min) / _step).floor() + 1;
  double _offsetOf(double kg) => (kg - _min) / _step * _gap;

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
      final kg = _min + i * _step;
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
      value: '${formatKg(widget.kg)} kg',
      increasedValue: formatKg(widget.kg + _step),
      decreasedValue: formatKg(widget.kg - _step),
      onIncrease: () => _c.jumpTo(_c.offset + _gap),
      onDecrease: () => _c.jumpTo(_c.offset - _gap),
      child: ExcludeSemantics(
        child: SizedBox(
          height: 84,
          child: LayoutBuilder(
            builder: (context, box) => Stack(alignment: Alignment.topCenter, children: [
              ShaderMask(
                shaderCallback: (r) => LinearGradient(colors: [Colors.black.withValues(alpha: 0), Colors.black, Colors.black, Colors.black.withValues(alpha: 0)], stops: const [0, 0.3, 0.7, 1]).createShader(r),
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
              IgnorePointer(child: Container(width: 4, height: 52, decoration: BoxDecoration(color: t.mint, borderRadius: BorderRadius.circular(2)))),
            ]),
          ),
        ),
      ),
    );
  }
}
