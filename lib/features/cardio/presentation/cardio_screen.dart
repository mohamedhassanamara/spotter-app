import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../health_import/data/health_import_service.dart';
import '../data/cardio_providers.dart';
import '../data/imported_providers.dart';
import '../data/imported_session_repository.dart';
import '../domain/engine_rank.dart';
import 'engine_orb.dart';
import 'fitness_snapshot.dart';
import 'imported_widgets.dart';
import '../../../core/platform/platform_words.dart';

/// The Cardio tab: Fitness snapshot, Engine, Import from Health, Imported sessions.
class CardioScreen extends ConsumerWidget {
  const CardioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Until the tab is first opened: subscribe to nothing. (Behind another tab Riverpod pauses it, and it keeps its last picture.)
    return OnceShown(builder: (context) => Scaffold(
      appBar: AppBar(title: const Text('Cardio')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom), children: const [
        SectionHeader('Fitness snapshot'),
        FitnessSnapshot(),
        SectionHeader('Engine'),
        _EngineCard(),
        SectionHeader('Import from Health'),
        _ImportCard(),
        SectionHeader('Imported sessions'),
        _SessionList(),
      ]),
    ));
  }
}

class _EngineCard extends ConsumerWidget {
  const _EngineCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(cardioSnapshotProvider);
    // Not known yet is not the same as none.
    final loading = snapshot.isLoading && !snapshot.hasValue;
    final pct = snapshot.value?.vo2Percentile;
    final rank = pct == null ? null : engineRankFromPercentile(pct);
    return GameCard(
      key: const ValueKey('cardio-engine'),
      onTap: () => context.push(Routes.cardioEngine),
      child: Row(children: [
        SizedBox.square(
          dimension: 72,
          child: Swap(
            id: loading ? 'loading' : rank?.tier ?? 'none',
            sized: false,
            alignment: Alignment.center,
            child: loading
                ? const SkeletonBox(height: 72, width: 72, radius: 36)
                : rank != null
                    ? EngineOrbPlaceholder(rank: rank)
                    : Center(child: Icon(Icons.local_fire_department_outlined, size: 40, color: AppColors.textTertiary)),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            RollingText(loading ? ' ' : rank?.name ?? 'No Engine yet', textKey: const ValueKey('cardio-engine-name'), style: AppType.titleL),
            RollingText(loading ? ' ' : rank == null ? 'Needs a VO2 max in ${PlatformWords.health}' : '${rank.heat.round()}° / 100° to the next level', style: TextStyle(color: AppColors.textSecondary)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded),
      ]),
    );
  }
}

/// The entry to the import list, and the gentle card when new workouts wait.
class _ImportCard extends ConsumerWidget {
  const _ImportCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestion = ref.watch(importSuggestionProvider).value;
    final svc = ref.read(healthImportProvider);
    return Column(children: [
      Reveal(
        child: suggestion == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GameCard(
          key: const ValueKey('cardio-import-suggestion'),
          accent: AppColors.accent,
          onTap: () => context.push(Routes.cardioImport),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.favorite_rounded, color: AppColors.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(suggestion.waiting == 1 ? 'New workout in Health' : '${suggestion.waiting} new workouts in Health', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('${suggestion.workout.label}, ${suggestion.workout.minutes} min${suggestion.waiting > 1 ? ' and more' : ''}', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              TextButton(key: const ValueKey('suggestion-later'), onPressed: () => svc.snooze(suggestion.workout.id), child: const Text('Not now')),
              TextButton(key: const ValueKey('suggestion-ignore'), onPressed: () => svc.hide(suggestion.workout.id), child: const Text("Don't ask about this one")),
            ]),
          ]),
        ),
      ),
      ),
      AppCard(
        key: const ValueKey('cardio-import'),
        onTap: () => context.push(Routes.cardioImport),
        child: Row(children: [
          Icon(Icons.download_rounded, color: AppColors.primary),
          SizedBox(width: 12),
          Expanded(child: Text('Import workouts of the last 30 days from ${PlatformWords.health}', style: TextStyle(fontWeight: FontWeight.w700))),
          Icon(Icons.chevron_right_rounded),
        ]),
      ),
    ]);
  }
}

/// Imported sessions, newest first, filterable by type.
class _SessionList extends ConsumerStatefulWidget {
  const _SessionList();

  @override
  ConsumerState<_SessionList> createState() => _SessionListState();
}

class _SessionListState extends ConsumerState<_SessionList> {
  String? _type;

  @override
  Widget build(BuildContext context) {
    final imported = ref.watch(importedSessionsProvider);
    return StableSlot(id: 'cardio-sessions', estimate: 96, child: imported.isLoading && !imported.hasValue ? null : _list(imported.value ?? const []));
  }

  Widget _list(List<ImportedRecord> records) {
    final all = records.reversed.toList();
    if (all.isEmpty) {
      return AppCard(key: ValueKey('cardio-empty'), child: Text('No sessions yet. Import a workout from ${PlatformWords.health} to see its zones, score and feedback.', style: TextStyle(color: AppColors.textSecondary)));
    }
    final types = <String, String>{for (final r in all) r.type: r.title};
    final shown = [for (final r in all) if (_type == null || r.type == _type) r];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (types.length > 1)
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(key: const ValueKey('filter-all'), label: const Text('All'), selected: _type == null, onSelected: (_) => setState(() => _type = null))),
            for (final e in types.entries)
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(key: ValueKey('filter-${e.key}'), label: Text(e.value), selected: _type == e.key, onSelected: (_) => setState(() => _type = e.key))),
          ]),
        ),
      AppCard(
        key: const ValueKey('cardio-sessions'),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: SmoothColumn(children: [for (final r in shown) _SessionRow(key: ValueKey('row-${r.id}'), rec: r)]),
      ),
    ]);
  }
}

class _SessionRow extends ConsumerWidget {
  const _SessionRow({super.key, required this.rec});
  final ImportedRecord rec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = ref.watch(sessionScoreProvider(rec.id));
    return ListTile(
      key: ValueKey('session-${rec.id}'),
      leading: score == null ? const SizedBox(width: 32, height: 32) : ScoreOrb(label: score.label),
      title: Text(rec.title),
      subtitle: Text('${DateFormat('EEE d MMM').format(rec.start)} · ${durationText(rec.row.durationSec)}${rec.row.avgHr == null ? '' : ' · avg ${rec.row.avgHr!.round()} bpm'}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (rec.rating != null) Text(rec.rating!.emoji, style: const TextStyle(fontSize: 20)),
        if (score != null) Padding(padding: const EdgeInsets.only(left: 6), child: Text(score.label.label, key: ValueKey('session-label-${rec.id}'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
        const Icon(Icons.chevron_right_rounded),
      ]),
      onTap: () => context.push(Routes.cardioDetails(rec.id)),
    );
  }
}
