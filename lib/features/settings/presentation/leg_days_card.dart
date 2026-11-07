import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../cardio/data/cardio_lift_providers.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/domain/leg_days.dart';

/// Settings → Cardio: which routines are leg days (weighted leg sets ≥ threshold). A leg day is a cardio rest day.
class LegDaysCard extends ConsumerWidget {
  const LegDaysCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentCardioSettingsProvider);
    final ctrl = ref.read(cardioSettingsControllerProvider);
    final routines = ref.watch(routineLegInfoProvider);
    String n(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        ListTile(
          title: const Text('Leg day threshold'),
          subtitle: const Text('A routine with at least this many weighted leg sets is a leg day. No cardio is planned on leg days.'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(key: const ValueKey('leg-threshold-minus'), icon: const Icon(Icons.remove_circle_outline), onPressed: s.legThreshold > 1 ? () => ctrl.setLegThreshold(s.legThreshold - 1) : null),
            Text(n(s.legThreshold), key: const ValueKey('leg-threshold-value'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            IconButton(key: const ValueKey('leg-threshold-plus'), icon: const Icon(Icons.add_circle_outline), onPressed: () => ctrl.setLegThreshold(s.legThreshold + 1)),
          ]),
        ),
        if (routines.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No routines yet.', style: TextStyle(color: AppColors.textSecondary))),
        for (final r in routines)
          ListTile(
            key: ValueKey('leg-row-${r.id}'),
            dense: true,
            leading: Icon(r.isLeg ? Icons.directions_walk_rounded : Icons.fitness_center_rounded, color: r.isLeg ? AppColors.warning : AppColors.textTertiary),
            title: Text(legDayLabel(r.name, r.legSets, threshold: s.legThreshold)),
            trailing: r.isLeg ? const Text('Leg day', style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700)) : null,
          ),
      ]),
    );
  }
}
