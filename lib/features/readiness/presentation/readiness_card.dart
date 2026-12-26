import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/smooth.dart';
import '../../../core/ui/surfaces.dart' show PlainRow, Rows;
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

    final sync1 = _SyncButton(syncing: sync.syncing, onSync: () => ref.read(healthSyncProvider.notifier).sync());
    final quiet = AppType.bodyS.copyWith(color: AppColors.textSecondary, height: 1.4);

    // Nothing from last night: say how to change that, nothing else.
    if (r.missing.length == 3) {
      return PlainRow(
        title: 'Nothing from last night',
        detail: ['Wear ${PlatformWords.yourWatch} to bed and I can tell how rested you are.', if (body.isNotEmpty) body].join('\n'),
        trailing: sync1,
      );
    }
    final color = r.calibrating ? AppColors.textSecondary : bandColor(r.band);
    final label = r.calibrating
        ? 'Getting to know you'
        : r.score == null
            ? 'Not known'
            : readinessWords(r.band);
    final notes = [
      if (r.calibrating) 'Day ${r.baselineDays} of ${ReadinessCalculator.calibrationDays}. Until I know what is normal for you, I treat every day as a good one.',
      if (r.missing.isNotEmpty) 'No ${r.missing.map(_plainMetric).join(' or ')} from last night, so this counts a little less.',
      if (overloaded.isNotEmpty) 'Much more ${overloaded.map((g) => g.label.toLowerCase()).join(', ')} than usual this week.',
      if (body.isNotEmpty) body,
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        ProgressRing(
          value: (r.score ?? ReadinessCalculator.neutralScore) / 100,
          color: color,
          size: 104,
          stroke: 8,
          child: RollingText(r.score?.toString() ?? '?', style: AppType.displayL.copyWith(fontSize: 40)),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Swap(id: label, child: Text(label, style: AppType.titleL.copyWith(color: AppColors.textPrimary))),
            const SizedBox(height: 4),
            Swap(id: r.reason, child: Text(_plainReason(r.reason), style: quiet)),
          ]),
        ),
      ]),
      SmoothColumn(children: [
        for (final n in notes) Padding(key: ValueKey(n), padding: const EdgeInsets.only(top: 12), child: Text(n, style: quiet)),
      ]),
      const SizedBox(height: 16),
      Rows(children: [
        _Metric(key: const ValueKey('metric-sleep'), label: 'Sleep', reading: r.sleep, format: formatSleep, higherIsBetter: true),
        _Metric(key: const ValueKey('metric-rhr'), label: 'Resting heart rate', reading: r.restingHr, format: (v) => '${v.round()} bpm', higherIsBetter: false),
        _Metric(key: const ValueKey('metric-hrv'), label: 'Heart rate variability', reading: r.hrv, format: (v) => '${v.round()} ms', higherIsBetter: true),
      ]),
      Row(children: [
        Expanded(
          child: RollingText(
            [
              'From ${source.name}',
              if (sync.lastSync != null) 'read at ${DateFormat('HH:mm').format(sync.lastSync!)}',
              if (energy != null) '${energy.round()} kcal burned yesterday',
              if (sync.error != null) 'the last try did not work',
            ].join(', '),
            maxLines: 3,
            style: AppType.caption.copyWith(color: AppColors.textTertiary),
          ),
        ),
        sync1,
      ]),
    ]);
  }

  static String _plainMetric(String m) => plainReadiness(m);
  static String _plainReason(String r) => plainReadiness(r);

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

/// Health's short names, in words.
String plainReadiness(String s) => s
    .replaceAll(RegExp(r'\bHRV\b'), 'heart rate variability')
    .replaceAll(RegExp(r'\b[Rr]esting HR\b'), 'resting heart rate')
    .replaceFirstMapped(RegExp(r'^[a-z]'), (m) => s.length > 24 ? m[0]!.toUpperCase() : m[0]!);

/// One number of last night next to what is usual.
class _Metric extends StatelessWidget {
  const _Metric({super.key, required this.label, required this.reading, required this.format, required this.higherIsBetter});
  final String label;
  final MetricReading reading;
  final String Function(double) format;
  final bool higherIsBetter;

  @override
  Widget build(BuildContext context) {
    final v = reading.value;
    final b = reading.baseline;
    final z = reading.z;
    final color = v == null
        ? AppColors.textTertiary
        : z == null || z.abs() < 0.5
            ? AppColors.textPrimary
            : z < 0
                ? AppColors.red
                : AppColors.green;
    return PlainRow(
      title: label,
      detail: b == null ? 'Still learning what is usual' : 'Usually ${format(b.mean)}',
      trailing: RollingText(v == null ? 'None' : format(v), align: TextAlign.end, style: v == null ? AppType.bodyS.copyWith(color: color) : AppType.number.copyWith(color: color)),
    );
  }
}
