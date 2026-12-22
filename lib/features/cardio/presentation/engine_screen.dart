import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../data/cardio_engine_providers.dart';
import '../data/cardio_providers.dart';
import '../data/health_access.dart';
import '../domain/engine_rank.dart';
import 'engine_chart.dart';
import 'engine_orb.dart';
import 'fitness_snapshot.dart';
import '../../../core/platform/platform_words.dart';

/// The Engine: your cardio rank. VO2 max percentile for age and sex is the main part.
class EngineScreen extends ConsumerWidget {
  const EngineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rank = ref.watch(engineRankProvider);
    final peak = ref.watch(enginePeakProvider);
    final snap = ref.watch(cardioSnapshotProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Engine'), actions: [IconButton(key: const ValueKey('engine-info'), tooltip: 'VO2 max diagnostics', icon: const Icon(Icons.info_outline_rounded), onPressed: () => showVo2Diagnostics(context, ref))]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        StableSlot(id: 'engine-top', estimate: 320, child: rank == null && !ref.watch(cardioSnapshotProvider).hasValue ? null : rank == null
          ? GameCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                snap?.vo2Max != null
                    ? 'VO2 max found (${snap!.vo2Max!.toStringAsFixed(1)}), but your rank needs your age and sex. Add them in Settings → Cardio${PlatformWords.isAndroid ? '' : ', or in your Health profile'}.'
                    : PlatformWords.isAndroid
                        ? 'No VO2 max found. Your watch\'s app (Fitbit, Samsung Health, Garmin…) has to share VO2 max with Health Connect; or Spotter cannot read it yet.'
                        : 'No VO2 max found. Apple Health creates one from outdoor walks, runs and hikes with your Watch; or Spotter cannot read it yet.',
                key: const ValueKey('engine-none'),
              ),
              const SizedBox(height: 8),
              Text(snap?.vo2Max != null ? (PlatformWords.isAndroid ? 'Health Connect does not store age or sex, so they are entered once in Spotter.' : 'Health never says whether access was granted, so check both.') : (PlatformWords.isAndroid ? 'Check that Spotter may read VO2 max in Health Connect, and that your watch\'s app shares it there.' : 'Health does not tell an app whether it may read VO2 max, so "none" can mean no data or no access.'), style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                FilledButton(key: const ValueKey('engine-how-to'), onPressed: () => showHealthHelp(context, ref), child: const Text('How to enable')),
                OutlinedButton(key: const ValueKey('engine-diagnostics'), onPressed: () => showVo2Diagnostics(context, ref), child: const Text('Diagnostics')),
              ]),
            ]),
          )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: EngineOrb(rank: rank, size: 250)),
          Center(child: RollingText(rank.progressLabel, textKey: const ValueKey('engine-label'), style: AppType.titleL)),
          if (peak != null) Center(child: Text('Peak: ${peak.name}', key: const ValueKey('engine-peak'), style: TextStyle(color: AppColors.textSecondary))),
          const SizedBox(height: 4),
          Center(child: Text('VO2 max percentile ${snap?.vo2Percentile?.round() ?? '–'} for your age and sex', style: TextStyle(fontSize: 12, color: AppColors.textTertiary))),
        ])),
        const SectionHeader('Your numbers'),
        const FitnessSnapshot(),
        const SectionHeader('History'),
        const EngineHistoryCard(),
        const SectionHeader('The seven forms'),
        _Ladder(rank: rank, percentile: snap?.vo2Percentile),
      ]),
    );
  }
}

class _Ladder extends StatelessWidget {
  const _Ladder({required this.rank, required this.percentile});
  final EngineRank? rank;
  final double? percentile;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const ValueKey('engine-ladder'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (final t in EngineTier.values.reversed)
          ListTile(
            key: ValueKey('ladder-${t.name}'),
            dense: true,
            leading: SizedBox(width: 40, height: 40, child: EngineOrb(rank: engineRankFromPercentile(t.percentileFrom + (t.percentileTo - t.percentileFrom) * 0.5), size: 40, gauge: false, animate: false)),
            title: Text(t.label, style: TextStyle(fontWeight: FontWeight.w800, color: rank?.tier == t ? engineColor(t) : AppColors.textPrimary)),
            subtitle: Text(t == EngineTier.supernova ? 'VO2 max in the top 3% for your age and sex' : 'VO2 max percentile ${t.percentileFrom.round()}–${t.percentileTo.round()}'),
            trailing: rank?.tier == t ? Text('You', style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w800)) : null,
          ),
      ]),
    );
  }
}
