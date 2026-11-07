import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../data/cardio_providers.dart';
import '../domain/engine_rank.dart';
import 'engine_orb.dart';

/// The Engine: your cardio rank. (Phase 6 replaces the stand-in orb with the animated one.)
class EngineScreen extends ConsumerWidget {
  const EngineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pct = ref.watch(cardioSnapshotProvider).value?.vo2Percentile;
    final rank = pct == null ? null : engineRankFromPercentile(pct);
    return Scaffold(
      appBar: AppBar(title: const Text('Engine')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (rank == null)
          const Text('Your Engine appears once Apple Health has a VO2 max for you. Outdoor walks, runs and hikes with your Watch create one.')
        else ...[
          Center(child: EngineOrbPlaceholder(rank: rank, size: 160)),
          const SizedBox(height: 12),
          Center(child: Text(rank.progressLabel, key: const ValueKey('engine-label'), style: AppType.titleL)),
        ],
        const SectionHeader('The seven forms'),
        for (final t in EngineTier.values)
          ListTile(
            leading: Icon(Icons.local_fire_department_rounded, color: engineColor(t)),
            title: Text(t.label),
            subtitle: Text(t == EngineTier.supernova ? 'VO2 max percentile 97+' : 'VO2 max percentile ${t.percentileFrom.round()}–${t.percentileTo.round()}'),
          ),
      ]),
    );
  }
}
