import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/domain/muscles.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/game_ui.dart';
import '../domain/body_regions.dart';
import 'anatomy_graph.dart';

/// "8", "8.5": sets, with the half a helping set adds.
String setsText(double v) {
  final half = (v * 2).round() / 2;
  return half == half.roundToDouble() ? half.toStringAsFixed(0) : half.toStringAsFixed(1);
}

/// Body → Volume, under the map: every muscle's sets of the last seven days on one scale. The solid part is the lifts that train it
/// directly, the light part the lifts it helps with (half a set each), the tick its usual week.
class VolumeRows extends StatelessWidget {
  const VolumeRows({super.key, required this.volume, required this.onMuscle});
  final Map<Muscle, GroupVolume> volume;
  final ValueChanged<Muscle> onMuscle;

  @override
  Widget build(BuildContext context) {
    final top = math.max(1.0, volume.values.fold<double>(0, (a, v) => math.max(a, math.max(v.sets, v.usual))));
    final small = AppType.caption.copyWith(color: AppColors.textSecondary);
    Widget key(Widget mark, String text) => Row(mainAxisSize: MainAxisSize.min, children: [mark, const SizedBox(width: 6), Text(text, style: small)]);
    Widget block(double alpha) => Container(width: 14, height: 8, decoration: BoxDecoration(color: AppColors.green.withValues(alpha: alpha), borderRadius: BorderRadius.circular(3)));
    return GameCard(
      key: const ValueKey('volume-rows'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('SETS, LAST 7 DAYS', style: AppType.label.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        Wrap(spacing: 14, runSpacing: 4, children: [
          key(block(1), 'Direct'),
          key(block(0.4), 'Helping, ½ each'),
          key(Container(width: 2, height: 12, color: AppColors.textPrimary), 'Usual week'),
        ]),
        for (final r in BodyRegion.values) ...[
          Padding(padding: const EdgeInsets.only(top: 14, bottom: 2), child: Text(r.label, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700))),
          for (final m in r.muscles) _row(context, m, volume[m] ?? const GroupVolume(recentSets: 0, weeklyAverage: 0), top),
        ],
      ]),
    );
  }

  Widget _row(BuildContext context, Muscle m, GroupVolume v, double top) {
    final c = volumeColor(volumeLevel(v));
    final scale = MediaQuery.textScalerOf(context);
    return InkWell(
      key: ValueKey('volume-${m.name}'),
      onTap: () => onMuscle(m),
      child: SizedBox(
        height: math.max(32, scale.scale(24)),
        child: Row(children: [
          SizedBox(width: scale.scale(88), child: Text(m.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(color: AppColors.textSecondary))),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final w = box.maxWidth - 2;
              return SizedBox(
                height: 16,
                child: Stack(children: [
                  Positioned(left: 0, right: 0, top: 4, height: 8, child: DecoratedBox(decoration: BoxDecoration(color: AppColors.surfaceTop, borderRadius: BorderRadius.circular(4)))),
                  Positioned(
                    left: 0,
                    top: 4,
                    height: 8,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Row(children: [
                        AnimatedContainer(duration: motion(context, Motion.slow), width: w * v.recentSets / top, color: c),
                        AnimatedContainer(duration: motion(context, Motion.slow), width: w * v.helpingSets * GroupVolume.helpingShare / top, color: c.withValues(alpha: 0.4)),
                      ]),
                    ),
                  ),
                  if (v.usual > 0) Positioned(left: w * v.usual / top, top: 1, width: 2, height: 14, child: ColoredBox(color: AppColors.textPrimary)),
                ]),
              );
            }),
          ),
          SizedBox(
            width: scale.scale(38),
            child: Text(setsText(v.sets), textAlign: TextAlign.end, maxLines: 1, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: v.sets == 0 ? AppColors.textTertiary : AppColors.textPrimary, fontFeatures: AppType.tabular)),
          ),
        ]),
      ),
    );
  }
}
