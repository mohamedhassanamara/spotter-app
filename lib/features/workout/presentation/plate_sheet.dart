import 'package:flutter/material.dart';

import '../../../core/domain/plates.dart';
import '../../coach/domain/suggestion_engine.dart' show formatKg;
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

/// A plate icon and [PlatePlan.chip]; tapping opens [showPlateSheet].
class PlateChip extends StatelessWidget {
  const PlateChip({super.key, required this.plan, required this.onTap});
  final PlatePlan plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.track,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.album_outlined, size: 14, color: t.mint),
            const SizedBox(width: 5),
            Flexible(
              child: Swap(
                id: plan.chip,
                child: Text(plan.chip, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(fontSize: 12, color: t.text, fontFeatures: AppType.tabular)),
              ),
            ),
          ]),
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
        : (m.none ? 'Same plates as the set before' : '${plan.chip} from the set before${prev == null ? '' : ' (${formatKg(prev)} kg)'}');
    return Column(key: const ValueKey('plate-sheet'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(setLabel == null ? 'Plates' : 'Plates · $setLabel', style: AppType.title),
      const SizedBox(height: 16),
      SizedBox(
        height: 150,
        child: CustomPaint(
          key: const ValueKey('plate-visual'),
          painter: _PlatesPainter(
            on: m.to.list,
            removed: m.remove.list,
            added: m.add.list,
            twoSided: plan.twoSided,
            plate: t.textSecondary,
            addedColor: t.mint,
            removedColor: AppColors.warning,
            bar: t.track,
          ),
        ),
      ),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text('${formatKg(plan.weight)} kg', key: const ValueKey('plate-total'), style: AppType.number.copyWith(color: t.text)),
        const SizedBox(width: 8),
        Expanded(child: Text('total', style: AppType.bodyS.copyWith(color: t.textSecondary))),
      ]),
      const SizedBox(height: 4),
      Text(
        [if (plan.base > 0) 'Bar ${formatKg(plan.base)} kg', perSide].join(' + '),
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
  _PlatesPainter({
    required this.on,
    required this.removed,
    required this.added,
    required this.twoSided,
    required this.plate,
    required this.addedColor,
    required this.removedColor,
    required this.bar,
  });

  /// The plates on one side after the change (heaviest first, nearest the collar), the ones coming off, the ones going on.
  final List<double> on, removed, added;
  final bool twoSided;
  final Color plate, addedColor, removedColor, bar;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    const gapMm = 3.0, collarMm = 30.0;
    // One scale for both axes: the largest plate fills the height; a side never overflows its half.
    final stack = [...on, ...removed];
    final sideMm = collarMm + stack.fold<double>(0, (t, p) => t + _size(p).$2 + gapMm) + 40;
    final half = twoSided ? size.width / 2 : size.width;
    final scale = [size.height / 460, (half - 24) / sideMm].reduce((a, b) => a < b ? a : b);
    final barPaint = Paint()..color = bar;
    final sleeveH = 50 * scale;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, cy - sleeveH / 2, size.width, sleeveH), Radius.circular(sleeveH / 2)), barPaint);

    // Which plates of [on] are new: the last [added] ones of each size.
    final newLeft = <double, int>{};
    for (final p in added) {
      newLeft[p] = (newLeft[p] ?? 0) + 1;
    }
    final onCount = <double, int>{};
    for (final p in on) {
      onCount[p] = (onCount[p] ?? 0) + 1;
    }

    void drawSide(double collarX, int dir) {
      final collarW = 14 * scale, collarH = 120 * scale;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(collarX, cy), width: collarW, height: collarH), Radius.circular(3 * scale)),
          Paint()..color = plate.withValues(alpha: 0.6));
      var x = collarX + dir * (collarW / 2 + 2 * scale);
      final seenSide = <double, int>{};
      for (final p in on) {
        final (d, th) = _size(p);
        final w = th * scale, h = d * scale;
        final r = Rect.fromLTWH(dir > 0 ? x : x - w, cy - h / 2, w, h);
        final n = (seenSide[p] = (seenSide[p] ?? 0) + 1);
        final isNew = n > (onCount[p]! - (newLeft[p] ?? 0));
        canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(3 * scale)), Paint()..color = isNew ? addedColor : plate);
        x += dir * (w + gapMm * scale);
      }
      for (final p in removed) {
        final (d, th) = _size(p);
        final w = th * scale, h = d * scale;
        final r = Rect.fromLTWH(dir > 0 ? x : x - w, cy - h / 2, w, h);
        canvas.drawRRect(
            RRect.fromRectAndRadius(r, Radius.circular(3 * scale)),
            Paint()
              ..color = removedColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5);
        x += dir * (w + gapMm * scale);
      }
    }

    if (twoSided) {
      final mid = size.width / 2;
      final inner = collarMm * scale;
      drawSide(mid + inner, 1);
      drawSide(mid - inner, -1);
    } else {
      drawSide(24, 1);
    }
  }

  @override
  bool shouldRepaint(_PlatesPainter old) =>
      old.on != on || old.removed != removed || old.added != added || old.twoSided != twoSided || old.plate != plate;
}
