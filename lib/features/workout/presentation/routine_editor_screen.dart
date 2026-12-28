import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/presentation/exercise_thumb.dart';
import '../../widgets/data/widget_sync.dart' show routineMinutes;
import '../data/routine_repository.dart';
import '../domain/set_targets.dart';
import 'replace_sheet.dart';
import 'routine_exercise_sheet.dart';
import 'superset_style.dart';

final _routineProvider = StreamProvider.family<RoutineWithExercises?, int>(
  (ref, id) => ref.watch(routineRepositoryProvider).watchRoutine(id),
);

/// A routine, made and changed: its exercises as cards that say it all. Tap one to change it, hold or drag the handle to move it.
class RoutineEditorScreen extends ConsumerWidget {
  const RoutineEditorScreen({super.key, required this.routineId});
  final int routineId;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final ids = await context.push<List<String>>(Routes.pickExercises);
    if (ids == null || ids.isEmpty) return;
    final catalog = await ref.read(catalogProvider.future), repo = ref.read(routineRepositoryProvider), settings = ref.read(currentSettingsProvider);
    for (final id in ids) {
      if (catalog[id] case final info?) await repo.addExercise(routineId, info, settings);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final routine = ref.watch(_routineProvider(routineId));
    final catalog = ref.watch(catalogProvider).value ?? const <String, ExerciseInfo>{};
    final repo = ref.read(routineRepositoryProvider);
    return AsyncBody(
      value: routine,
      builder: (r) {
        if (r == null) {
          return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.delete_outline, title: 'Routine deleted', message: ''));
        }
        final labels = supersetLabels(r.exercises, id: (e) => e.id, group: (e) => e.supersetGroup);
        final n = r.exercises.length, sets = r.exercises.fold(0, (a, e) => a + e.targetSets);
        return Scaffold(
          appBar: AppBar(
            title: InkWell(
              onTap: () async {
                final name = await promptText(context, title: 'Rename routine', initial: r.routine.name);
                if (name != null && name.trim().isNotEmpty) await repo.rename(routineId, name);
              },
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(r.routine.name, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 6),
                Icon(Icons.edit_rounded, size: 18, color: AppColors.textSecondary),
              ]),
            ),
            actions: [
              IconButton(
                tooltip: 'Delete routine',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () async {
                  final ok = await confirm(context, title: 'Delete routine?', message: 'Past sessions are kept.', action: 'Delete', destructive: true);
                  if (!ok) return;
                  await repo.delete(routineId);
                  if (context.mounted) context.pop();
                },
              ),
            ],
          ),
          floatingActionButton: r.exercises.isEmpty
              ? null
              : FloatingActionButton.extended(
                  key: const ValueKey('add-exercises'),
                  onPressed: () => _add(context, ref),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add'),
                ),
          body: Swap(
            id: r.exercises.isEmpty,
            fill: true,
            child: r.exercises.isEmpty
                ? ListView(padding: const EdgeInsets.fromLTRB(24, 40, 24, 24), children: [
                    const EmptyState(
                      icon: Icons.playlist_add_rounded,
                      title: 'What’s in it?',
                      message: 'Tick all your exercises at once. I fill in sets and reps, and you change what you like.',
                    ),
                    const SizedBox(height: 12),
                    SButton(key: const ValueKey('add-exercises'), label: 'Add exercises', icon: Icons.add_rounded, onPressed: () => _add(context, ref)),
                  ])
                : HeldOrder<RoutineExercise>(
                    items: r.exercises,
                    idOf: (e) => e.id,
                    onReorder: (next) => repo.reorder([for (final e in next) e.id]),
                    builder: (context, ordered, reorder) => PresenceBuilder<RoutineExercise>(
                      items: ordered,
                      idOf: (e) => e.id,
                      builder: (context, shown) => ReorderableListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                        header: Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                          child: Text(
                            '$n ${n == 1 ? 'exercise' : 'exercises'} · $sets ${sets == 1 ? 'set' : 'sets'} · about ${routineMinutes(r.exercises)} min',
                            style: AppType.bodyS.copyWith(color: t.textSecondary),
                          ),
                        ),
                        onReorderItem: (from, to) {
                          // (What is on its way out still has a place here, but not in the new order.)
                          final moved = [...shown];
                          moved.insert(to, moved.removeAt(from));
                          reorder([for (final p in moved) if (!p.leaving) p.item]);
                        },
                        children: [
                          for (final (i, p) in shown.indexed)
                            PresenceItem(
                              key: ValueKey(p.item.id),
                              presence: p,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _ExerciseCard(
                                  row: p.item,
                                  index: i,
                                  info: catalog[p.item.exerciseId],
                                  catalog: catalog,
                                  superset: labels[p.item.id],
                                  onTap: () => editRoutineExercise(context, routineId: routineId, rowId: p.item.id),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}

/// An exercise of the routine: its whole name, each kind of set as a chip, the rest, and what may stand in for it.
class _ExerciseCard extends ConsumerWidget {
  const _ExerciseCard({required this.row, required this.index, required this.info, required this.catalog, required this.superset, required this.onTap});
  final RoutineExercise row;
  final int index;
  final ExerciseInfo? info;
  final Map<String, ExerciseInfo> catalog;
  final ({String label, Color color})? superset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final program = ref.watch(programProvider).value;
    final plan = routineTargets(row, program, compound: info?.isCompound ?? false);
    final own = replacementsOf(row, program, catalog);
    final name = row.displayName ?? info?.name ?? row.exerciseId;
    return AppCard(
      key: ValueKey('edit-${row.id}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 14),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (info != null)
            Pressable(
              key: ValueKey('routine-thumb-${row.id}'),
              onTap: () => context.push(Routes.exercise(row.exerciseId)),
              semanticLabel: 'Open $name',
              child: ExerciseThumb(exercise: info!, size: 52, radius: 12),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Reveal(
                child: superset == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text('Superset ${superset!.label}', key: ValueKey('routine-superset-${row.id}'), style: AppType.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: superset!.color)),
                      ),
              ),
              Text(name, style: AppType.title.copyWith(fontSize: 17, height: 1.2, color: t.text)),
              const SizedBox(height: 3),
              Text(
                [
                  effortOf(plan.sets),
                  if (row.restSeconds > 0) 'rest ${formatClock(Duration(seconds: row.restSeconds))}',
                  if (plan.warmups > 0) '${plan.warmups} warm-up',
                ].join(' · '),
                style: AppType.caption.copyWith(fontSize: 13, height: 1.3, color: t.textSecondary),
              ),
            ]),
          ),
          ReorderableDragStartListener(
            index: index,
            child: SizedBox(width: 44, height: 44, child: Icon(Icons.drag_indicator_rounded, size: 22, color: t.textTertiary)),
          ),
        ]),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final g in groupTargets(plan.sets))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(10)),
                child: Text('${g.length} × ${repsText(g.first.range)}', style: AppType.title.copyWith(fontSize: 15, color: t.text, fontFeatures: AppType.tabular)),
              ),
          ]),
        ),
        if (own.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10, right: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.swap_horiz_rounded, size: 18, color: t.textTertiary),
              const SizedBox(width: 6),
              Expanded(child: Text('or ${[for (final e in own) e.name].join(', ')}', key: ValueKey('replacements-${row.id}'), style: AppType.caption.copyWith(fontSize: 13, height: 1.3, color: t.textSecondary))),
            ]),
          ),
      ]),
    );
  }
}
