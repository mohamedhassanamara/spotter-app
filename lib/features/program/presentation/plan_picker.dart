import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart' show AppCard;
import '../domain/starter_plans.dart';

/// Days a week and equipment, and the plan that follows from them. Everything on one screen: the plan changes as you choose.
class PlanPicker extends StatelessWidget {
  const PlanPicker({super.key, required this.days, required this.dumbbells, required this.onDays, required this.onDumbbells});
  final int days;
  final bool dumbbells;
  final ValueChanged<int> onDays;
  final ValueChanged<bool> onDumbbells;

  StarterPlan get plan => StarterPlan.forDays(days, dumbbellsOnly: dumbbells);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        for (var d = 2; d <= 6; d++) ...[
          if (d > 2) const SizedBox(width: 8),
          Expanded(
            child: Pressable(
              key: ValueKey('days-$d'),
              haptic: true,
              onTap: () => onDays(d),
              semanticLabel: '$d days a week',
              child: Semantics(
                selected: d == days,
                child: AnimatedContainer(
                  duration: motion(context, Motion.quick),
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: d == days ? t.mint : t.raised, borderRadius: BorderRadius.circular(Radii.control)),
                  child: Text('$d', style: AppType.titleL.copyWith( color: d == days ? t.onMint : t.text)),
                ),
              ),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 12),
      SSegmented<bool>(
        segments: const [SSegment(false, 'Full gym', key: ValueKey('gear-gym')), SSegment(true, 'Only dumbbells', key: ValueKey('gear-dumbbells'))],
        selected: dumbbells,
        onChanged: onDumbbells,
      ),
      const SizedBox(height: 16),
      Swap(id: plan.id, duration: Motion.medium, child: AppCard(child: PlanOutline(plan: plan))),
    ]);
  }
}

/// What a plan is, day by day.
class PlanOutline extends StatelessWidget {
  const PlanOutline({super.key, required this.plan});
  final StarterPlan plan;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(plan.name, key: ValueKey('plan-${plan.id}'), style: AppType.titleL.copyWith(color: t.text)),
      const SizedBox(height: 2),
      Text(plan.pitch, style: AppType.body.copyWith(color: t.textSecondary)),
      const SizedBox(height: 12),
      for (final d in plan.days)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.outline))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(d.name, style: AppType.title.copyWith(color: t.text))),
              Text('about ${d.minutes} min', style: AppType.bodyS.copyWith(color: t.textSecondary)),
            ]),
            const SizedBox(height: 2),
            Text(d.exercises.map((e) => e.name).join(', '), style: AppType.bodyS.copyWith(color: t.textSecondary)),
          ]),
        ),
    ]);
  }
}
