import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/ui/ui.dart';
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
/// trained in the last two weeks that are back (listing all 20 fresh muscles would be noise). A row of the Home list card.
class RecoveryRow extends ConsumerWidget {
  const RecoveryRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(recoveryProvider);
    if (r == null) return const SizedBox.shrink();
    final trained = [for (final m in Muscle.values) if (r.of(m).lastHitAt != null) m];
    final ready = [for (final m in trained) if (r.of(m).band == RecoveryBand.ready) m];
    final recovering = r.inBand(RecoveryBand.recovering);
    final fatigued = r.inBand(RecoveryBand.fatigued);
    Widget line(RecoveryBand b, List<Muscle> ms) => Text.rich(
          TextSpan(children: [
            TextSpan(text: '${b.label}: ', style: TextStyle(color: recoveryColor(b), fontWeight: FontWeight.w600)),
            TextSpan(text: muscleNames(ms)),
          ]),
          key: ValueKey('recovery-${b.name}'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        );
    return ListRow(
      key: const ValueKey('recovery-card'),
      icon: Icons.accessibility_new_rounded,
      iconColor: fatigued.isNotEmpty ? AppColors.red : (recovering.isNotEmpty ? AppColors.yellow : AppColors.green),
      title: const Text('Recovery'),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (trained.isEmpty) const Text('Everything is fresh: nothing trained in the last two weeks.'),
        if (ready.isNotEmpty) line(RecoveryBand.ready, ready),
        if (recovering.isNotEmpty) line(RecoveryBand.recovering, recovering),
        if (fatigued.isNotEmpty) line(RecoveryBand.fatigued, fatigued),
      ]),
      maxSubtitleLines: 8,
      onTap: () => context.go('${Routes.progress}?tab=body&mode=recovery'),
    );
  }
}
