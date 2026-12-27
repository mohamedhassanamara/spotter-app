import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../data/cardio_providers.dart';
import '../data/imported_providers.dart';
import '../data/imported_session_repository.dart';
import '../domain/max_hr.dart';
import '../domain/session_analysis.dart';
import '../domain/session_text.dart';
import 'after/emoji_rating.dart';
import 'imported_widgets.dart';

/// The heart-rate samples of a session: what was stored with it, or read again from Health.
final importedSessionSamplesProvider = FutureProvider.autoDispose.family<List<HrSample>, int>((ref, id) async {
  final rec = await ref.watch(importedSessionRepositoryProvider).byId(id);
  if (rec == null) return const [];
  if (rec.heart.isNotEmpty) return rec.heart;
  final source = ref.watch(cardioHealthSourceProvider);
  final full = (await source.workouts(rec.start.subtract(const Duration(minutes: 1)), rec.end.add(const Duration(minutes: 1)), withHr: true)).where((w) => w.id == rec.row.healthWorkoutId).firstOrNull;
  return combineHeartRate([full?.hr ?? const <HrSample>[], await source.heartRateSamples(rec.start, rec.end)]);
});

/// A session that was done: the heart-rate graph with its zone bands, the zone breakdown, the score and a short message. A reference page: only
/// what arrives late fades in.
class CardioDetailsScreen extends ConsumerWidget {
  const CardioDetailsScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rec = ref.watch(importedSessionsProvider).value?.where((r) => r.id == id).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Session')),
      body: Swap(id: rec == null, fill: true, child: rec == null ? const SkeletonList() : _Body(rec: rec)),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.rec});
  final ImportedRecord rec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = rec.row;
    final loaded = ref.watch(importedSessionSamplesProvider(rec.id));
    final loading = loaded.isLoading && !loaded.hasValue;
    final samples = loaded.value ?? const <HrSample>[];
    final snap = ref.watch(cardioSnapshotProvider).value;
    final zones = snap?.zones();
    final verdict = ref.watch(sessionVerdictProvider(rec.id)).value;
    final a = rec.analysis;
    String n(double? v, [int d = 0]) => v == null ? '–' : v.toStringAsFixed(d);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(rec.title, key: const ValueKey('details-title'), style: AppType.titleL),
      Text(DateFormat('EEEE d MMMM, HH:mm').format(rec.start), style: TextStyle(color: AppColors.textSecondary)),
      const SizedBox(height: 12),
      // As tall as the card that is coming, so the page below stays put.
      StableSlot(id: 'cardio-score', estimate: 92, child: verdict == null ? null :
        GameCard(
          key: const ValueKey('details-score'),
          child: Row(children: [
            ScoreOrb(label: verdict.score.label, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(verdict.score.label.label, key: const ValueKey('details-label'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                Text('Score ${verdict.score.score} / 100${verdict.score.estimated ? ' (estimated, no heart rate)' : ''}', key: const ValueKey('details-score-value'), style: TextStyle(color: AppColors.textSecondary)),
                if (verdict.bests.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(spacing: 6, runSpacing: 4, children: [
                      for (final b in verdict.bests) Chip(key: ValueKey('pb-${b.name}'), avatar: Icon(Icons.emoji_events_rounded, size: 16, color: AppColors.warning), label: Text('PB · ${b.label}', style: const TextStyle(fontSize: 12)), visualDensity: VisualDensity.compact),
                    ]),
                  ),
              ]),
            ),
          ]),
        )),
      Reveal(child: verdict?.feedback == null ? null : Padding(
        padding: const EdgeInsets.only(top: 10),
        child: GameCard(key: const ValueKey('details-feedback'), child: Text(verdict!.feedback!, style: const TextStyle(fontSize: 15, height: 1.35))),
      )),
      const SizedBox(height: 10),
      GameCard(
        child: Wrap(spacing: 24, runSpacing: 12, children: [
          _Stat('Time', durationText(row.durationSec)),
          _Stat('Average', row.avgHr == null ? '–' : '${n(row.avgHr)} bpm'),
          _Stat('Highest', row.maxHr == null ? '–' : '${n(row.maxHr)} bpm'),
          if (a.mainZone != null) _Stat('Main zone', 'Z${a.mainZone} · ${n(a.mainZonePct)}%'),
          if (row.kcal != null) _Stat('Calories', '${n(row.kcal)} kcal'),
          if (row.load != null) _Stat('Load', n(row.load)),
          if (row.hrDriftPct != null) _Stat('Heart-rate drift', '${n(row.hrDriftPct!.abs() < 0.05 ? 0 : row.hrDriftPct, 1)}%'),
          if (row.hrRecovery1m != null) _Stat('1-min recovery', '${n(row.hrRecovery1m)} bpm'),
          if ((row.distanceM ?? 0) > 0) _Stat('Distance', '${(row.distanceM! / 1000).toStringAsFixed(2)} km'),
          if (row.completionPct != null && rec.planned != null) _Stat('Of the plan', '${n(row.completionPct)}%'),
          if (row.inZonePct != null) _Stat('On target', '${n(row.inZonePct)}%'),
          _Stat('XP', '+${row.xpEarned}'),
        ]),
      ),
      if (rec.planned case final p?) ...[
        const SectionHeader('What was planned'),
        GameCard(
          key: const ValueKey('details-planned'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sessionTitle(p), style: AppType.title),
            const SizedBox(height: 4),
            Text(sessionInstruction(p), style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
          ]),
        ),
      ],
      const SectionHeader('Heart rate'),
      GameCard(
        child: SizedBox(
          height: 150,
          child: Swap(id: loading ? 0 : samples.isEmpty || zones == null ? 1 : 2, fill: true, child: loading ? const SizedBox.expand() : samples.isEmpty || zones == null
              ? Center(child: Text('No heart rate was recorded.', style: TextStyle(color: AppColors.textSecondary)))
              // The heart rate draws itself from left to right when the page opens.
              : DrawIn(
                  duration: Motion.emphasized,
                  builder: (_, t) => CustomPaint(key: const ValueKey('details-graph'), size: const Size(double.infinity, 150), painter: ZoneHrGraphPainter(samples: samples, start: rec.start, end: rec.end, zones: zones, progress: t)),
                )),
        ),
      ),
      if (a.hasHeartRate) ...[
        const SectionHeader('Time in zone'),
        GameCard(key: const ValueKey('details-zones'), child: ZoneBreakdown(zoneSeconds: a.zoneSeconds)),
      ],
      const SectionHeader('How did it feel?'),
      GameCard(
        child: EmojiRating(selected: rec.rating, onSelect: (r) => ref.read(importedSessionRepositoryProvider).setRating(rec.id, r)),
      ),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ]);
}
