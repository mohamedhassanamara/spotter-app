import '../../../core/domain/units.dart';
import 'package:flutter/material.dart';

import '../../../core/domain/plates.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';

/// Logger v3: the plates for one set of plate-loaded equipment, and the change from the set before.
class PlatePlan {
  const PlatePlan({required this.move, required this.weight, this.previousWeight, this.base = 0});

  final PlateMove move;

  /// The set's total load (kg) and the previous set's, when there is one.
  final double weight;
  final double? previousWeight;

  /// The bar / sled the plates go on (part of [weight] when the equipment counts it).
  final double base;

  bool get twoSided => move.twoSided;
  String get _side => twoSided ? ' / side' : '';

  /// The chip on the active set: "Load 15 / side", "+5 / side", "−2.5 / side", "−10 +15 / side", "Same plates", "Bar only".
  String get chip {
    if (move.to.isEmpty && move.remove.isEmpty) return base > 0 ? 'Bar only' : 'No plates';
    if (move.to.isEmpty) return 'Strip −${move.remove.text}$_side';
    if (move.fromEmpty) return 'Load ${move.to.text}$_side';
    if (move.none) return 'Same plates';
    return [
      if (move.remove.count > 0) '−${move.remove.text}',
      if (move.add.count > 0) '+${move.add.text}',
    ].join(' ') + _side;
  }
}

/// One side of the bar as it should look for this set, what to change written under it. Plates that are new slide on in heat; tapping opens
/// [showPlateSheet].
class PlateDock extends StatelessWidget {
  const PlateDock({super.key, required this.plan, required this.onTap});
  final PlatePlan plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Plates: ${plan.chip}',
      child: SizedBox(
        width: 124,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          SizedBox(height: 50, width: 124, child: PlatesDrawing(plan: plan, oneSide: true)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Swap(id: plan.chip, child: Text(plan.chip, maxLines: 1, style: AppType.bodyS.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular))),
          ),
        ]),
      ),
    );
  }
}

/// The plates to scale. When the set changes, plates that come off leave over the end of the bar and new ones slide on.
class PlatesDrawing extends StatelessWidget {
  const PlatesDrawing({super.key, required this.plan, this.oneSide = false});
  final PlatePlan plan;
  final bool oneSide;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final m = plan.move;
    return TweenAnimationBuilder<double>(
      key: ValueKey('${m.to.text}|${m.add.text}|${m.remove.text}'),
      tween: Tween(begin: 0, end: 1),
      duration: motion(context, const Duration(milliseconds: 620)),
      builder: (_, v, _) => CustomPaint(
        painter: _PlatesPainter(
          v: v,
          on: m.to.list,
          removed: m.remove.list,
          added: m.add.list,
          twoSided: plan.twoSided && !oneSide,
          plate: AppColors.outlineBright,
          addedColor: t.mint,
          bar: AppColors.outline,
          light: t.text,
        ),
      ),
    );
  }
}

Future<void> showPlateSheet(BuildContext context, PlatePlan plan, {String? setLabel}) => showAppSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SheetBody(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        children: [PlateSheetContent(plan: plan, setLabel: setLabel)],
      ),
    );

/// The sheet: a to-scale drawing of the plates on each side (added plates in mint, plates coming off as dashed outlines),
/// the total, and the change from the previous set.
class PlateSheetContent extends StatelessWidget {
  const PlateSheetContent({super.key, required this.plan, this.setLabel});
  final PlatePlan plan;
  final String? setLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final m = plan.move;
    final perSide = m.to.text.isEmpty ? 'no plates' : '${m.to.text}${plan.twoSided ? ' each side' : ''}';
    final prev = plan.previousWeight;
    final change = m.to.isEmpty && m.remove.isEmpty
        ? 'Nothing to load'
        : m.fromEmpty
        ? 'Load from an empty ${plan.twoSided ? 'bar' : 'peg'}'
        : (m.none ? 'Same plates as the set before' : '${plan.chip} from the set before${prev == null ? '' : ' (${formatKg(prev)} $unitLabel)'}');
    return Column(key: const ValueKey('plate-sheet'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(setLabel == null ? 'Plates' : 'Plates · $setLabel', style: AppType.title),
      const SizedBox(height: 16),
      SizedBox(
        height: 150,
        child: PlatesDrawing(key: const ValueKey('plate-visual'), plan: plan),
      ),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text('${formatKg(plan.weight)} $unitLabel', key: const ValueKey('plate-total'), style: AppType.number.copyWith(color: t.text)),
        const SizedBox(width: 8),
        Expanded(child: Text('total', style: AppType.bodyS.copyWith(color: t.textSecondary))),
      ]),
      const SizedBox(height: 4),
      Text(
        [if (plan.base > 0) 'Bar ${formatKg(plan.base)} $unitLabel', perSide].join(' + '),
        key: const ValueKey('plate-per-side'),
        style: AppType.body.copyWith(color: t.text),
      ),
      const SizedBox(height: 4),
      Text(change, key: const ValueKey('plate-change'), style: AppType.bodyS.copyWith(color: m.none || m.fromEmpty ? t.textSecondary : t.mint)),
    ]);
  }
}

/// Plate sizes to scale (mm): diameter and thickness of common iron plates.
final Map<double, (double, double)> _plateMm = {
  25: (450, 32),
  20: (450, 27),
  15: (400, 24),
  10: (325, 20),
  5: (230, 17),
  2.5: (190, 14),
  1.25: (160, 11),
  0.5: (130, 8),
};

(double, double) _size(double kg) {
  final hit = _plateMm[kg];
  if (hit != null) return hit;
  final keys = _plateMm.keys.toList()..sort();
  final k = keys.lastWhere((x) => x <= kg, orElse: () => keys.first);
  return _plateMm[k]!;
}

class _PlatesPainter extends CustomPainter {
  _PlatesPainter({required this.v, required this.on, required this.removed, required this.added, required this.twoSided, required this.plate, required this.addedColor, required this.bar, required this.light});

  /// 0 → 1: the change from the set before, happening.
  final double v;

  /// The plates on one side after the change (heaviest first, nearest the collar), the ones coming off, the ones going on.
  final List<double> on, removed, added;
  final bool twoSided;
  final Color plate, addedColor, bar, light;

  Paint _metal(Rect r, Color c, [double alpha = 1]) => Paint()
    ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.3, 1], colors: [
      Color.lerp(c, light, 0.5)!.withValues(alpha: alpha),
      c.withValues(alpha: alpha),
      Color.lerp(c, AppColors.black, 0.5)!.withValues(alpha: alpha),
    ]).createShader(r);

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    const gapMm = 4.0;
    // One scale for both axes: the largest plate fills the height; a side never overflows its half.
    final sideMm = 70 + on.fold<double>(0, (t, p) => t + _size(p).$2 + gapMm) + 60;
    final half = twoSided ? size.width / 2 - 10 : size.width - 26;
    final scale = [size.height / 450, half / sideMm].reduce((a, b) => a < b ? a : b);
    // Thin plates need some body to be told apart at this size.
    final fat = (half / (sideMm * scale)).clamp(1.0, 2.8);
    final sleeve = (50 * scale).clamp(6.0, 20.0);

    void drawSide(double collarX, int dir, double end) {
      final sleeveR = Rect.fromLTRB(dir > 0 ? collarX : end, cy - sleeve / 2, dir > 0 ? end : collarX, cy + sleeve / 2);
      canvas.drawRRect(RRect.fromRectAndRadius(sleeveR, Radius.circular(sleeve / 4)), _metal(sleeveR, bar));
      final cw = (16 * scale).clamp(4.0, 10.0), ch = (120 * scale).clamp(12.0, 60.0);
      final collar = Rect.fromCenter(center: Offset(collarX, cy), width: cw, height: ch);
      canvas.drawRRect(RRect.fromRectAndRadius(collar, const Radius.circular(2)), _metal(collar, plate));
      var x = collarX + dir * (cw / 2 + 1.5);
      final counts = <double, int>{}, total = <double, int>{};
      for (final p in on) {
        total[p] = (total[p] ?? 0) + 1;
      }
      void one(double p, double at, Color c, double alpha) {
        final (d, th) = _size(p);
        final w = th * scale * fat, h = d * scale;
        final r = Rect.fromLTWH(dir > 0 ? at : at - w, cy - h / 2, w, h);
        final rr = RRect.fromRectAndRadius(r, Radius.circular((w / 3).clamp(1.0, 5.0)));
        canvas.drawRRect(rr, _metal(r, c, alpha));
        if (w > 5) canvas.drawRect(Rect.fromLTWH(r.left + w * 0.24, r.top + 4, 1, h - 8), Paint()..color = light.withValues(alpha: 0.3 * alpha));
      }

      // Off first, over the end of the bar.
      final off = Curves.easeInCubic.transform((v / 0.45).clamp(0.0, 1.0));
      if (off < 1) {
        var at = x;
        for (final p in on.where((p) => !added.contains(p))) {
          at += dir * (_size(p).$2 * fat + gapMm) * scale;
        }
        for (final p in removed) {
          one(p, at + dir * off * (end - at).abs(), plate, 1 - off);
          at += dir * (_size(p).$2 * fat + gapMm) * scale;
        }
      }
      var n = 0;
      for (final p in on) {
        final seen = counts[p] = (counts[p] ?? 0) + 1;
        final isNew = seen > total[p]! - added.where((a) => a == p).length;
        // One after the other, as hands do it.
        final from = 0.35 + 0.1 * (isNew ? n++ : 0);
        final k = isNew ? Curves.easeOutCubic.transform(((v - from) / 0.45).clamp(0.0, 1.0)) : 1.0;
        if (k > 0) one(p, x + dir * (1 - k) * (end - x).abs(), isNew ? addedColor : plate, k);
        x += dir * (_size(p).$2 * fat + gapMm) * scale;
      }
    }

    if (twoSided) {
      final mid = size.width / 2;
      final shaft = Rect.fromLTRB(mid - 24, cy - sleeve / 3.4, mid + 24, cy + sleeve / 3.4);
      canvas.drawRect(shaft, _metal(shaft, bar));
      drawSide(mid + 20, 1, size.width);
      drawSide(mid - 20, -1, 0);
    } else {
      final shaft = Rect.fromLTRB(0, cy - sleeve / 3.4, 16, cy + sleeve / 3.4);
      canvas.drawRect(shaft, _metal(shaft, bar));
      drawSide(16, 1, size.width);
    }
  }

  @override
  bool shouldRepaint(_PlatesPainter o) => o.v != v || o.on != on || o.removed != removed || o.added != added || o.plate != plate || o.addedColor != addedColor;
}
