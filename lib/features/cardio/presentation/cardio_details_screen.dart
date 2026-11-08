import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_session_repository.dart';
import '../data/cardio_zones.dart';
import '../domain/max_hr.dart';
import '../domain/session_text.dart';
import 'after/complete_widgets.dart';

/// The heart-rate samples of a finished session (re-read from Health).
final cardioSessionSamplesProvider = FutureProvider.autoDispose.family<List<HrSample>, int>((ref, id) async {
  final rec = await ref.watch(cardioSessionRepositoryProvider).byId(id);
  if (rec == null) return const [];
  return ref.watch(cardioHealthSourceProvider).heartRateSamples(rec.row.startedAt, rec.row.endedAt ?? rec.row.startedAt);
});

/// A finished session: how it felt (the emoji), the numbers, the heart-rate graph. No animation: it is a reference page.
class CardioDetailsScreen extends ConsumerWidget {
  const CardioDetailsScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(finishedCardioRecordsProvider).value;
    final rec = rows?.where((r) => r.row.id == id).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Session')),
      body: rec == null ? const Center(child: CircularProgressIndicator()) : _Body(rec: rec),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.rec});
  final CardioRecord rec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = rec.row;
    final samples = ref.watch(cardioSessionSamplesProvider(row.id)).value ?? const <HrSample>[];
    final snap = ref.watch(cardioSnapshotProvider).value;
    final zones = snap == null ? null : zonesFor(snap, ref.watch(currentCardioSettingsProvider), rec.modality);
    final z = mainZone(rec.planned);
    final secs = (row.endedAt ?? row.startedAt).difference(row.startedAt).inSeconds;
    String n(double? v, [int d = 0]) => v == null ? '–' : v.toStringAsFixed(d);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(sessionTitle(rec.planned), key: const ValueKey('details-title'), style: AppType.titleL),
      Text('${DateFormat('EEEE d MMMM, HH:mm').format(row.startedAt)} · ${rec.modality.label}', style: const TextStyle(color: AppColors.textSecondary)),
      const SizedBox(height: 12),
      GameCard(
        child: Row(children: [
          Text(rec.rating?.emoji ?? '–', key: const ValueKey('details-emoji'), style: const TextStyle(fontSize: 40)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('How it felt', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              Text(rec.rating?.label ?? 'Not rated', key: const ValueKey('details-rating'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      GameCard(
        child: Wrap(spacing: 24, runSpacing: 12, children: [
          _Stat('Time', '${secs ~/ 60} min'),
          _Stat('Done', '${n(row.completionPct)}%'),
          _Stat('In range', row.timeInZonePct == null ? '–' : '${n(row.timeInZonePct)}%'),
          _Stat('Average', row.avgHr == null ? '–' : '${n(row.avgHr)} bpm'),
          _Stat('Highest', row.maxHr == null ? '–' : '${n(row.maxHr)} bpm'),
          if (row.hrDriftPct != null) _Stat('Heart-rate drift', '${n(row.hrDriftPct, 1)}%'),
          if (row.hrRecovery1m != null) _Stat('1-min recovery', '${n(row.hrRecovery1m)} bpm'),
          _Stat('XP', '+${row.xpEarned}'),
        ]),
      ),
      const SizedBox(height: 10),
      GameCard(
        child: SizedBox(
          height: 130,
          child: samples.isEmpty || zones == null
              ? const Center(child: Text('No heart rate was recorded.', style: TextStyle(color: AppColors.textSecondary)))
              : CustomPaint(size: const Size(double.infinity, 130), painter: HrGraphPainter(samples: samples, start: row.startedAt, end: row.endedAt ?? row.startedAt, zoneLow: zones.zone(z).low, zoneHigh: zones.zone(z).high, t: 1)),
        ),
      ),
      const SizedBox(height: 10),
      Text(rec.planned.why, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ]);
}
