import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/smooth.dart';
import '../../../core/ui/surfaces.dart' show IconChip;
import '../../../core/widgets/common.dart';
import '../domain/readiness.dart';
import '../../../core/platform/platform_words.dart';

/// The band in words a person would use.
String readinessWords(ReadinessBand b) => switch (b) { ReadinessBand.green => 'Well rested', ReadinessBand.yellow => 'A bit tired', ReadinessBand.red => 'Tired' };

/// Today's score and band, the three metrics vs. baseline, and a plain-English reason.
class ReadinessCard extends ConsumerWidget {
  const ReadinessCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(todayReadinessProvider);
    return StableSlot(
      id: 'home-readiness',
      estimate: 250,
      child: r == null ? null : Swap(id: r.missing.length == 3, duration: Motion.medium, child: _card(context, ref, r)),
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, ReadinessResult r) {
    final sync = ref.watch(healthSyncProvider);
    final source = ref.watch(healthSourceProvider);
    final overloaded = ref.watch(overloadedGroupsProvider);
    final energy = _energyYesterday(ref);
    final body = ref.watch(energyProvider).describe().split('\n').where((l) => !l.startsWith('No nutrition')).join('\n');
    final bodyLine = Text(body, key: const ValueKey('nutrition-line'), style: TextStyle(color: AppColors.textSecondary, fontSize: 12));

    // No recovery data at all: one compact line so the main action stays above the fold.
    if (r.missing.length == 3) {
      return GameCard(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(children: [
          IconChip(icon: Icons.favorite_border_rounded, color: AppColors.textSecondary, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                'Nothing from last night. Wear ${PlatformWords.yourWatch} to bed and I can tell how rested you are.',
                style: AppType.bodyS.copyWith(fontSize: 13, color: AppColors.textSecondary),
              ),
              if (body.isNotEmpty) ...[const SizedBox(height: 4), bodyLine],
            ]),
          ),
          _SyncButton(syncing: sync.syncing, onSync: () => ref.read(healthSyncProvider.notifier).sync()),
        ]),
      );
    }
    final color = r.calibrating ? AppColors.accent : bandColor(r.band);
    final scoreText = r.score?.toString() ?? '—';
    final label = r.calibrating
        ? 'Day ${r.baselineDays} of ${ReadinessCalculator.calibrationDays}'
        : r.score == null
            ? 'Not known'
            : readinessWords(r.band);

    return GameCard(
      accent: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProgressRing(
                value: (r.score ?? ReadinessCalculator.neutralScore) / 100,
                color: color,
                size: 88,
                stroke: 8,
                child: RollingText(scoreText, style: AppType.displayL.copyWith(fontSize: 30)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Last night', style: AppType.label.copyWith(color: AppColors.textSecondary)),
                    const SizedBox(height: 2),
                    Swap(id: label, child: Text(label, style: AppType.title.copyWith(color: color, fontSize: 22))),
                    const SizedBox(height: 4),
                    Swap(id: r.reason, child: Text(r.reason, style: const TextStyle(height: 1.3))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _Metric(label: 'HRV', reading: r.hrv, format: (v) => '${v.round()} ms', higherIsBetter: true)),
              Expanded(child: _Metric(label: 'Resting HR', reading: r.restingHr, format: (v) => '${v.round()} bpm', higherIsBetter: false)),
              Expanded(child: _Metric(label: 'Sleep', reading: r.sleep, format: formatSleep, higherIsBetter: true)),
            ],
          ),
          SmoothColumn(children: [
          if (r.calibrating)
            Padding(
              key: const ValueKey('calibrating'),
              padding: EdgeInsets.only(top: 10),
              child: Text('I am learning what is normal for you. Until then I treat every day as a good one.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            ),
          if (r.missing.isNotEmpty)
            Padding(
              key: const ValueKey('missing'),
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: AppColors.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      r.missing.length == 3
                          ? 'Nothing from last night. Wear ${PlatformWords.yourWatch} to bed, or check access in Settings.'
                          : 'No ${r.missing.join(' or ')} from last night, so this counts a little less.',
                      style: TextStyle(color: AppColors.warning, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          if (overloaded.isNotEmpty)
            Padding(
              key: const ValueKey('overloaded'),
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.trending_up_rounded, size: 16, color: AppColors.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Much more ${overloaded.map((g) => g.label.toLowerCase()).join(', ')} than usual this week.',
                      style: TextStyle(color: AppColors.warning, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          if (body.isNotEmpty) Padding(key: const ValueKey('body'), padding: const EdgeInsets.only(top: 8), child: bodyLine),
          ]),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: RollingText(
                  [
                    source.name,
                    if (sync.lastSync != null) 'synced ${DateFormat('HH:mm').format(sync.lastSync!)}',
                    if (energy != null) 'active energy yesterday ${energy.round()} kcal',
                    if (sync.error != null) 'sync failed',
                  ].join(' · '),
                  maxLines: 3,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ),
              _SyncButton(syncing: sync.syncing, onSync: () => ref.read(healthSyncProvider.notifier).sync()),
            ],
          ),
        ],
      ),
    );
  }

  double? _energyYesterday(WidgetRef ref) {
    final rows = ref.watch(dailyMetricsProvider).value;
    if (rows == null || rows.length < 2) return null;
    final now = ref.watch(clockProvider)();
    final key = dayKey(addDays(dateOnly(now), -1));
    return rows.where((r) => r.date == key).firstOrNull?.activeEnergyKcal;
  }
}

/// Refresh, which turns into a small spinner in its own place while the sync runs.
class _SyncButton extends StatelessWidget {
  const _SyncButton({required this.syncing, required this.onSync});
  final bool syncing;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Refresh from Health',
        onPressed: syncing ? null : onSync,
        icon: Swap(
          id: syncing,
          sized: false,
          alignment: Alignment.center,
          child: SizedBox.square(
            dimension: 24,
            child: syncing ? const Padding(padding: EdgeInsets.all(3), child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.refresh_rounded),
          ),
        ),
      );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.reading, required this.format, required this.higherIsBetter});
  final String label;
  final MetricReading reading;
  final String Function(double) format;
  final bool higherIsBetter;

  @override
  Widget build(BuildContext context) {
    final v = reading.value;
    final b = reading.baseline;
    final z = reading.z;
    final color = z == null
        ? AppColors.textPrimary
        : z <= -0.5
            ? AppColors.red
            : z >= 0.5
                ? AppColors.green
                : AppColors.textPrimary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        RollingText(v == null ? '–' : format(v),
            style: AppType.number.copyWith(fontSize: 18, color: v == null ? AppColors.textSecondary : color)),
        Text(
          b == null ? 'no baseline' : 'base ${format(b.mean)}',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}
