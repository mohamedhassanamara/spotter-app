import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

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

/// Cardio as a page of its own (deep links); its place in the app is the last tab of Progress.
class CardioScreen extends StatelessWidget {
  const CardioScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Cardio')), body: const CardioBody());
}

/// The Engine, the heart's numbers, and the sessions brought in from Health.
class CardioBody extends StatelessWidget {
  const CardioBody({super.key});

  @override
  Widget build(BuildContext context) {
    // Until first opened: subscribe to nothing. (Behind another tab Riverpod pauses it, and it keeps its last picture.)
    return OnceShown(builder: (context) => ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom), children: const [
      _EngineCard(),
      _Sessions(),
      SectionHeader('Your heart'),
      FitnessSnapshot(),
    ]));
  }
}

/// What was brought in, and the way to bring in more. With nothing yet the button under the first card does it all.
class _Sessions extends ConsumerWidget {
  const _Sessions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final none = ref.watch(importedSessionsProvider).value?.isEmpty ?? false;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (none)
        Padding(
          key: const ValueKey('cardio-empty'),
          padding: const EdgeInsets.only(top: 20),
          child: SButton(key: const ValueKey('cardio-import'), label: 'Add a run, ride or walk', onPressed: () => context.push(Routes.cardioImport)),
        )
      else ...[
        const SectionHeader('Sessions'),
        const _SessionList(),
      ],
      _ImportCard(row: !none),
    ]);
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
    if (!loading && rank == null) {
      return Pressable(
        key: const ValueKey('cardio-engine'),
        onTap: () => context.push(Routes.cardioEngine),
        scale: 0.985,
        child: Column(children: [
          const SizedBox(height: 12),
          // The first rank, unlit: what there is to light.
          Opacity(opacity: 0.55, child: EngineOrb(rank: engineRankFromPercentile(1), size: 148, gauge: false)),
          const SizedBox(height: 16),
          Text('Light your engine', key: const ValueKey('cardio-engine-name'), textAlign: TextAlign.center, style: AppType.displayL),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('Lifting ranks your muscles. This one ranks your heart. An outdoor walk or run with a watch gives it its first number.', textAlign: TextAlign.center, style: AppType.body.copyWith(color: AppColors.textSecondary)),
          ),
        ]),
      );
    }
    return Pressable(
      key: const ValueKey('cardio-engine'),
      onTap: () => context.push(Routes.cardioEngine),
      scale: 0.985,
      child: Row(children: [
        SizedBox.square(
          dimension: 84,
          child: Swap(
            id: loading ? 'loading' : rank?.tier ?? 'none',
            sized: false,
            alignment: Alignment.center,
            child: loading
                ? const SkeletonBox(height: 84, width: 84, radius: 42)
                : rank != null
                    ? EngineOrbPlaceholder(rank: rank)
                    : const SizedBox.shrink(),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            RollingText(loading ? ' ' : rank?.name ?? ' ', textKey: const ValueKey('cardio-engine-name'), style: rank == null ? AppType.titleL : AppType.displayL),
            Text(loading ? ' ' : rank == null ? ' ' : '${rank.heat.round()} of 100 to the next level', style: TextStyle(color: AppColors.textSecondary)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded),
      ]),
    );
  }
}

/// The entry to the import list, and the gentle card when new workouts wait.
class _ImportCard extends ConsumerWidget {
  const _ImportCard({required this.row});

  /// The way in at the end of the list.
  final bool row;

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
      if (row) PlainRow(
        key: const ValueKey('cardio-import'),
        onTap: () => context.push(Routes.cardioImport),
        leading: Icon(Icons.add_rounded, size: 28, color: context.tokens.action),
        leadingWidth: 44,
        title: 'Add from ${PlatformWords.health}',
        detail: 'Runs, rides and walks of the last 30 days',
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
      SizedBox(
        key: const ValueKey('cardio-sessions'),
        child: Rows(children: [for (final r in shown) _SessionRow(key: ValueKey('row-${r.id}'), rec: r)]),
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
      contentPadding: EdgeInsets.zero,
      key: ValueKey('session-${rec.id}'),
      leading: score == null ? const SizedBox(width: 32, height: 32) : ScoreOrb(label: score.label),
      title: Text(rec.title),
      subtitle: Text('${DateFormat('EEE d MMM').format(rec.start)}, ${durationText(rec.row.durationSec)}${rec.row.avgHr == null ? '' : ', average ${rec.row.avgHr!.round()} bpm'}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (rec.rating != null) Text(rec.rating!.emoji, style: const TextStyle(fontSize: 20)),
        if (score != null) Padding(padding: const EdgeInsets.only(left: 6), child: Text(score.label.label, key: ValueKey('session-label-${rec.id}'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
        const Icon(Icons.chevron_right_rounded),
      ]),
      onTap: () => context.push(Routes.cardioDetails(rec.id)),
    );
  }
}
