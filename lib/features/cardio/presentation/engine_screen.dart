import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_engine_providers.dart';
import '../data/cardio_plan_repository.dart';
import '../data/cardio_providers.dart';
import '../data/health_access.dart';
import '../domain/engine_rank.dart';
import 'engine_chart.dart';
import 'engine_orb.dart';

/// The Engine: your cardio rank. VO2 max percentile for age and sex is the main part; the efficiency trend adds at most half a level.
class EngineScreen extends ConsumerWidget {
  const EngineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rank = ref.watch(engineRankProvider);
    final peak = ref.watch(enginePeakProvider);
    final snap = ref.watch(cardioSnapshotProvider).value;
    final plan = ref.watch(cardioPlanProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Engine'), actions: [IconButton(key: const ValueKey('engine-info'), tooltip: 'VO2 max diagnostics', icon: const Icon(Icons.info_outline_rounded), onPressed: () => showVo2Diagnostics(context, ref))]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        if (rank == null)
          GameCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                snap?.vo2Max != null
                    ? 'VO2 max found (${snap!.vo2Max!.toStringAsFixed(1)}), but your rank needs your age and sex. Add them in Settings → Cardio, or in your Health profile.'
                    : 'No VO2 max found. Apple Health creates one from outdoor walks, runs and hikes with your Watch; or Spotter cannot read it yet.',
                key: const ValueKey('engine-none'),
              ),
              const SizedBox(height: 8),
              Text(snap?.vo2Max != null ? 'Health never says whether access was granted, so check both.' : 'Health does not tell an app whether it may read VO2 max, so "none" can mean no data or no access.', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                FilledButton(key: const ValueKey('engine-how-to'), onPressed: () => showHealthHelp(context, ref), child: const Text('How to enable')),
                OutlinedButton(key: const ValueKey('engine-diagnostics'), onPressed: () => showVo2Diagnostics(context, ref), child: const Text('Diagnostics')),
              ]),
            ]),
          )
        else ...[
          Center(child: EngineOrb(rank: rank, size: 250)),
          Center(child: Text(rank.progressLabel, key: const ValueKey('engine-label'), style: AppType.titleL)),
          if (peak != null) Center(child: Text('Peak: ${peak.name}', key: const ValueKey('engine-peak'), style: const TextStyle(color: AppColors.textSecondary))),
          const SizedBox(height: 4),
          Center(child: Text('VO2 max percentile ${snap?.vo2Percentile?.round() ?? '–'} for your age and sex', style: const TextStyle(fontSize: 12, color: AppColors.textTertiary))),
        ],
        const SectionHeader('Your numbers'),
        const _StatCards(),
        const SectionHeader('History'),
        const EngineHistoryCard(),
        const SectionHeader('The seven forms'),
        _Ladder(rank: rank, percentile: snap?.vo2Percentile),
        if (plan != null) ...[
          const SectionHeader('This week'),
          GameCard(onTap: () => context.go(Routes.cardio), child: Row(children: [const Expanded(child: Text('See this week\'s sessions and your plan')), const Icon(Icons.chevron_right_rounded)])),
        ],
      ]),
    );
  }
}

class _StatCards extends ConsumerWidget {
  const _StatCards();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vo2 = ref.watch(vo2TrendProvider).value;
    final rhr = ref.watch(rhrTrendProvider).value;
    final z2 = ref.watch(zone2HoursMonthProvider);
    final eff = ref.watch(efficiencyTrendsProvider);
    Widget arrow(BodyTrend? t, {required bool upIsGood}) {
      if (t == null || t.arrow == 0) return const Icon(Icons.trending_flat_rounded, size: 18, color: AppColors.textSecondary);
      final good = (t.arrow > 0) == upIsGood;
      return Icon(t.arrow > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded, size: 18, color: good ? AppColors.primary : AppColors.warning);
    }

    Widget card(String key, String label, String value, Widget? trailing) => Expanded(
          child: GameCard(
            key: ValueKey(key),
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 2),
              Row(children: [Flexible(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))), if (trailing != null) ...[const SizedBox(width: 4), trailing]]),
            ]),
          ),
        );
    return Column(children: [
      Row(children: [
        card('stat-vo2', 'VO2 max', vo2?.latest == null ? '–' : vo2!.latest!.toStringAsFixed(1), arrow(vo2, upIsGood: true)),
        const SizedBox(width: 8),
        card('stat-rhr', 'Resting heart rate', rhr?.latest == null ? '–' : '${rhr!.latest!.round()} bpm', arrow(rhr, upIsGood: false)),
      ]),
      const SizedBox(height: 8),
      Row(children: [card('stat-z2', 'Easy-effort hours this month', '${z2.toStringAsFixed(1)} h', null)]),
      const SizedBox(height: 8),
      GameCard(
        key: const ValueKey('stat-efficiency'),
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Efficiency: how much you hold at an easy heart rate', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          if (eff.isEmpty) const Text('Log your machine level in a few easy sessions to see this.', style: TextStyle(fontSize: 13)),
          for (final e in eff)
            Text('${e.modality.label}: ${e.modality.isRunning ? '${e.last.toStringAsFixed(1)} km/h' : 'Level ${e.last.toStringAsFixed(1)}'} at an easy effort, ${e.up ? '↑ from' : '↓ from'} ${e.first.toStringAsFixed(1)}', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      ),
    ]);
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
            trailing: rank?.tier == t ? const Text('You', style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w800)) : null,
          ),
      ]),
    );
  }
}
