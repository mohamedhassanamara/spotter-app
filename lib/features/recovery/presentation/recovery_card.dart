import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/smooth.dart';
import '../../../core/ui/pressable.dart';
import '../../../core/ui/surfaces.dart' show PlainRow, Rows;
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
    Widget line(RecoveryBand b, List<Muscle> ms, String title) => PlainRow(
          key: ValueKey('recovery-${b.name}'),
          leading: Container(width: 12, height: 12, decoration: BoxDecoration(color: recoveryColor(b), shape: BoxShape.circle)),
          leadingWidth: 28,
          title: title,
          detail: _sentence(muscleNames(ms)),
        );
    return Pressable(
      key: const ValueKey('recovery-card'),
      onTap: () {
        // From a sheet: the sheet goes, the map comes.
        final router = GoRouter.of(context);
        final route = ModalRoute.of(context);
        if (route is PopupRoute) Navigator.of(context).pop();
        router.go('${Routes.progress}?tab=body&mode=recovery');
      },
      scale: 0.99,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Your muscles', style: AppType.titleL.copyWith(fontSize: 22))),
          Text('See the map', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
          Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
        ]),
        const SizedBox(height: 4),
        if (trained.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('All fresh. Nothing trained in the last two weeks.', style: AppType.body.copyWith(color: AppColors.textSecondary))),
        Rows(children: [
          if (fatigued.isNotEmpty) line(RecoveryBand.fatigued, fatigued, 'Give these a rest'),
          if (recovering.isNotEmpty) line(RecoveryBand.recovering, recovering, 'Nearly there'),
          if (ready.isNotEmpty) line(RecoveryBand.ready, ready, 'Ready again'),
        ]),
      ]),
    );
  }

  static String _sentence(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
