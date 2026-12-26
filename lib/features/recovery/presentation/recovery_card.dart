import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/smooth.dart';
import '../../../core/ui/surfaces.dart' show IconChip;
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../ranks/presentation/anatomy_graph.dart' show recoveryColor;
import '../domain/recovery.dart';

/// Lowercase muscle names with both chest heads shown as "chest".
String muscleNames(Iterable<Muscle> ms) {
  final set = ms.toSet();
  final out = <String>[];
  for (final m in Muscle.values) {
    if (!set.contains(m)) continue;
    if (m == Muscle.upperChest && set.contains(Muscle.lowerChest)) {
      out.add('chest');
      continue;
    }
    if (m == Muscle.lowerChest && set.contains(Muscle.upperChest)) continue;
    out.add(m.label.toLowerCase());
  }
  return out.join(', ');
}

/// Home: "Ready: chest, triceps, front delt · Recovering: quadriceps, glutes". Ready lists muscles
/// trained in the last two weeks that are back (listing all 20 fresh muscles would be noise).
class RecoveryCard extends ConsumerWidget {
  const RecoveryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(recoveryProvider);
    return StableSlot(id: 'home-recovery', estimate: 110, child: r == null ? null : _card(context, r));
  }

  Widget _card(BuildContext context, RecoveryState r) {
    final trained = [for (final m in Muscle.values) if (r.of(m).lastHitAt != null) m];
    final ready = [for (final m in trained) if (r.of(m).band == RecoveryBand.ready) m];
    final recovering = r.inBand(RecoveryBand.recovering);
    final fatigued = r.inBand(RecoveryBand.fatigued);
    // One band per line: a bar in the band's color, its name, then the muscles in a quieter tone.
    Widget line(RecoveryBand b, String names) => Padding(
          key: ValueKey(b),
          padding: const EdgeInsets.only(top: 8),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(width: 3, decoration: BoxDecoration(color: recoveryColor(b), borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${b.label}: ', style: TextStyle(color: recoveryColor(b), fontWeight: FontWeight.w700)),
                    TextSpan(text: names, style: TextStyle(color: AppColors.textSecondary)),
                  ]),
                  key: ValueKey('recovery-${b.name}'),
                  style: AppType.bodyS.copyWith(height: 1.4),
                ),
              ),
            ]),
          ),
        );
    return GameCard(
      key: const ValueKey('recovery-card'),
      onTap: () => context.go('${Routes.progress}?tab=body&mode=recovery'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconChip(icon: Icons.healing_rounded, size: 34, color: fatigued.isNotEmpty ? AppColors.red : (recovering.isNotEmpty ? AppColors.yellow : AppColors.green)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Text('MUSCLE RECOVERY', style: AppType.label.copyWith(color: AppColors.textSecondary))),
            SmoothColumn(children: [
            if (trained.isEmpty)
              Padding(
                key: const ValueKey('fresh'),
                padding: const EdgeInsets.only(top: 4),
                child: Text('Everything is fresh: nothing trained in the last two weeks.', style: AppType.bodyS),
              ),
            // What needs care is named; the rest is ready and does not need a list.
            if (fatigued.isNotEmpty) line(RecoveryBand.fatigued, muscleNames(fatigued)),
            if (recovering.isNotEmpty) line(RecoveryBand.recovering, muscleNames(recovering)),
            if (ready.isNotEmpty)
              line(
                RecoveryBand.ready,
                ready.length <= 3
                    ? muscleNames(ready)
                    : recovering.isEmpty && fatigued.isEmpty
                        ? 'everything you trained'
                        : 'everything else',
              ),
            ]),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
      ]),
    );
  }
}
