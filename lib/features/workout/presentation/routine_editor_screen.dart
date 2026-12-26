import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/training.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/presentation/exercise_thumb.dart';
import '../../program/data/program_repository.dart';
import '../../program/domain/program.dart';
import '../data/routine_repository.dart';
import 'replace_sheet.dart';
import 'superset_style.dart';

final _routineProvider = StreamProvider.family<RoutineWithExercises?, int>(
  (ref, id) => ref.watch(routineRepositoryProvider).watchRoutine(id),
);

class RoutineEditorScreen extends ConsumerWidget {
  const RoutineEditorScreen({super.key, required this.routineId});
  final int routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routine = ref.watch(_routineProvider(routineId));
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final repo = ref.read(routineRepositoryProvider);
    return AsyncBody(
      value: routine,
      builder: (r) {
        if (r == null) {
          return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.delete_outline, title: 'Routine deleted', message: ''));
        }
        final labels = supersetLabels(r.exercises, id: (e) => e.id, group: (e) => e.supersetGroup);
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
                  final ok = await confirm(context,
                      title: 'Delete routine?', message: 'Past sessions are kept.', action: 'Delete', destructive: true);
                  if (!ok) return;
                  await repo.delete(routineId);
                  if (context.mounted) context.pop();
                },
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final id = await context.push<String>(Routes.pickExercise);
              final info = id == null ? null : catalog[id] ?? (await ref.read(catalogProvider.future))[id];
              if (info != null) await repo.addExercise(routineId, info, ref.read(currentSettingsProvider));
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add exercise'),
          ),
          body: Swap(id: r.exercises.isEmpty, fill: true, child: r.exercises.isEmpty
              ? const EmptyState(
                  icon: Icons.playlist_add_rounded,
                  title: 'Add exercises',
                  message: 'Pick what you do on this day. Sets, reps and rest are filled in, and you can change them.',
                )
              : HeldOrder<RoutineExercise>(items: r.exercises, idOf: (e) => e.id, onReorder: (next) => repo.reorder([for (final e in next) e.id]), builder: (context, ordered, reorder) => PresenceBuilder<RoutineExercise>(items: ordered, idOf: (e) => e.id, builder: (context, shown) => ReorderableListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  onReorderItem: (from, to) {
                    // (What is on its way out still has a place here, but not in the new order.)
                    final moved = [...shown];
                    moved.insert(to, moved.removeAt(from));
                    reorder([for (final p in moved) if (!p.leaving) p.item]);
                  },
                  children: [
                    for (final (:p, :e, :i) in [for (final p in shown) (p: p, e: p.item, i: r.exercises.indexWhere((x) => x.id == p.item.id))])
                      PresenceItem(key: ValueKey(e.id), presence: p, child: Padding(
                        padding: EdgeInsets.zero,
                        child: Pressable(
                          key: ValueKey('edit-${e.id}'),
                          scale: 0.985,
                          onTap: () => _edit(context, ref, e, i >= 0 && i + 1 < r.exercises.length ? r.exercises[i + 1] : null, r.exercises, catalog),
                          child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.tokens.hairline, width: 0.5))),
                          child: Row(
                            children: [
                              // The superset's mark slides in and pushes the row aside.
                              Reveal(axis: Axis.horizontal, child: labels[e.id] == null ? null : Builder(builder: (context) { final l = labels[e.id]!; return Row(mainAxisSize: MainAxisSize.min, children: [
                                Container(
                                  key: ValueKey('routine-superset-${e.id}'),
                                  width: 4,
                                  height: 52,
                                  decoration: BoxDecoration(color: l.color, borderRadius: BorderRadius.circular(2)),
                                ),
                                const SizedBox(width: 6),
                                SizedBox(
                                  width: 24,
                                  child: Text(l.label, style: AppType.label.copyWith(color: l.color, letterSpacing: 0)),
                                ),
                              ]); })),
                              if (catalog[e.exerciseId] != null) ...[
                                ExerciseThumb(exercise: catalog[e.exerciseId]!, size: 44, radius: 10),
                                const SizedBox(width: 12),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId,
                                        style: AppType.title),
                                    const SizedBox(height: 3),
                                    if (decodeSlots(e.programSlots).isEmpty)
                                      Text(
                                        '${e.targetSets} × ${e.repMin == e.repMax ? e.repMin : '${e.repMin} to ${e.repMax}'}, rest ${formatClock(Duration(seconds: e.restSeconds))}',
                                        style: TextStyle(color: AppColors.textSecondary),
                                      )
                                    else
                                      _ProgramRowInfo(row: e),
                                  ],
                                ),
                              ),
                              Padding(padding: const EdgeInsets.only(left: 8), child: Icon(Icons.drag_handle_rounded, color: AppColors.textTertiary)),
                            ],
                          ),
                          ),
                        ),
                      )),
                  ],
                )))),
        );
      },
    );
  }

  /// Everything about one exercise of the day, in one sheet: its sets, reps and rest, and what else can be done with it.
  Future<void> _edit(BuildContext context, WidgetRef ref, RoutineExercise e, RoutineExercise? next, List<RoutineExercise> all, Map<String, ExerciseInfo> catalog) async {
    final actions = _RowActions(row: e, next: next);
    final what = decodeSlots(e.programSlots).isNotEmpty ? await _editProgramRow(context, ref, e, actions) : await _editTargets(context, ref, e, actions);
    if (what == null || !context.mounted) return;
    final repo = ref.read(routineRepositoryProvider);
    switch (what) {
      case _RowAction.open:
        await context.push(Routes.exercise(e.exerciseId));
      case _RowAction.replace:
        await _replace(context, ref, e, catalog);
      case _RowAction.link:
        await repo.toggleSupersetWithNext(e, next!, all);
      case _RowAction.remove:
        await repo.removeExercise(e.id);
    }
  }

  /// Program substitutions first, then the library; the replacement takes the row's place and prescription. History is untouched.
  Future<void> _replace(BuildContext context, WidgetRef ref, RoutineExercise e, Map<String, ExerciseInfo> catalog) async {
    final all = catalog.isEmpty ? await ref.read(catalogProvider.future) : catalog;
    final program = await ref.read(programProvider.future);
    if (!context.mounted) return;
    final slots = decodeSlots(e.programSlots);
    final slot = slots.isEmpty ? null : program.slot(slots.first);
    final id = await pickReplacement(
      context,
      name: e.displayName ?? all[e.exerciseId]?.name ?? e.exerciseId,
      currentExerciseId: e.exerciseId,
      slot: slot,
      options: programOptions(slot, all.values),
    );
    final info = id == null ? null : all[id];
    if (info == null || info.id == e.exerciseId) return;
    await ref.read(routineRepositoryProvider).replaceExercise(e, info, program: program);
  }

  Future<_RowAction?> _editTargets(BuildContext context, WidgetRef ref, RoutineExercise e, Widget actions) async {
    var min = e.repMin, max = e.repMax, sets = e.targetSets, rest = e.restSeconds, rir = e.targetRir;
    final saved = await showAppSheet<Object>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SafeArea(top: false, child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(e.displayName ?? ref.read(catalogProvider).value?[e.exerciseId]?.name ?? e.exerciseId,
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: StepperField(
                    label: 'Reps from',
                    value: '$min',
                    onMinus: () => setState(() => min = (min - 1).clamp(1, max)),
                    onPlus: () => setState(() => min = (min + 1).clamp(1, max)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StepperField(
                    label: 'to',
                    value: '$max',
                    onMinus: () => setState(() => max = (max - 1).clamp(min, 50)),
                    onPlus: () => setState(() => max = (max + 1).clamp(min, 50)),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: StepperField(
                    label: 'Sets',
                    value: '$sets',
                    onMinus: () => setState(() => sets = (sets - 1).clamp(1, 10)),
                    onPlus: () => setState(() => sets = (sets + 1).clamp(1, 10)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StepperField(
                    label: 'Reps left',
                    value: '$rir',
                    onMinus: () => setState(() => rir = (rir - 1).clamp(0, 5)),
                    onPlus: () => setState(() => rir = (rir + 1).clamp(0, 5)),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              StepperField(
                label: 'Rest',
                value: formatClock(Duration(seconds: rest)),
                onMinus: () => setState(() => rest = (rest - 15).clamp(15, 900)),
                onPlus: () => setState(() => rest = (rest + 15).clamp(15, 900)),
              ),
              const SizedBox(height: 20),
              FilledButton(key: const ValueKey('targets-save'), onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save')),
              const SizedBox(height: 12),
              actions,
            ],
          ),
        )),
      ),
    );
    if (saved == true) {
      await ref.read(routineRepositoryProvider).updateExercise(
            e.id,
            range: RepRange(min, max),
            targetSets: sets,
            restSeconds: rest,
            targetRir: rir,
          );
    }
    return saved is _RowAction ? saved : null;
  }
}

enum _RowAction { open, replace, link, remove }

/// What else can be done with an exercise of the day. Each closes the sheet with its answer.
class _RowActions extends StatelessWidget {
  const _RowActions({required this.row, required this.next});
  final RoutineExercise row;
  final RoutineExercise? next;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final linked = next != null && row.supersetGroup != null && row.supersetGroup == next!.supersetGroup;
    Widget line(String key, IconData icon, String title, _RowAction a, {String? detail, Color? color}) => PlainRow(
          key: ValueKey('$key-${row.id}'),
          onTap: () => Navigator.of(context).pop(a),
          leading: Icon(icon, color: color ?? t.textSecondary),
          leadingWidth: 40,
          title: title,
          detail: detail,
          chevron: false,
        );
    return Rows(children: [
      line('open', Icons.menu_book_outlined, 'How to do it', _RowAction.open),
      line('replace', Icons.swap_horiz_rounded, 'Swap for another exercise', _RowAction.replace),
      if (next != null) line('link', Icons.link_rounded, linked ? 'Separate from the next one' : 'Superset with the next one', _RowAction.link, detail: linked ? null : 'One set of each, back to back'),
      line('remove', Icons.delete_outline_rounded, 'Take it out', _RowAction.remove, color: t.danger),
    ]);
  }
}

enum _ProgramEdit { save, reset }

/// Program rows: rep range, set count and rest override the program; "Reset to program" clears them.
Future<_RowAction?> _editProgramRow(BuildContext context, WidgetRef ref, RoutineExercise e, Widget actions) async {
  final program = await ref.read(programProvider.future);
  if (!context.mounted) return null;
  final slot = program.slot(decodeSlots(e.programSlots).first);
  final base = slot?.repRange ?? RepRange(e.repMin, e.repMax);
  var min = e.overrideRepMin ?? base.min, max = e.overrideRepMax ?? base.max, sets = e.targetSets, rest = e.restSeconds;
  final action = await showAppSheet<Object>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(top: false, child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(e.displayName ?? ref.read(catalogProvider).value?[e.exerciseId]?.name ?? e.exerciseId, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Program: ${slot?.workingSets ?? '–'} × $base reps · rest ${slot?.rest?.text ?? 'none'}',
                style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: StepperField(
                  key: const ValueKey('override-min'),
                  label: 'Reps from',
                  value: '$min',
                  onMinus: () => setState(() => min = (min - 1).clamp(1, max)),
                  onPlus: () => setState(() => min = (min + 1).clamp(1, max)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StepperField(
                  key: const ValueKey('override-max'),
                  label: 'to',
                  value: '$max',
                  onMinus: () => setState(() => max = (max - 1).clamp(min, 50)),
                  onPlus: () => setState(() => max = (max + 1).clamp(min, 50)),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: StepperField(
                  key: const ValueKey('override-sets'),
                  label: 'Working sets',
                  value: '$sets',
                  onMinus: () => setState(() => sets = (sets - 1).clamp(1, 10)),
                  onPlus: () => setState(() => sets = (sets + 1).clamp(1, 10)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StepperField(
                  label: 'Rest',
                  value: formatClock(Duration(seconds: rest)),
                  onMinus: () => setState(() => rest = (rest - 15).clamp(0, 900)),
                  onPlus: () => setState(() => rest = (rest + 15).clamp(0, 900)),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            FilledButton(key: const ValueKey('override-save'), onPressed: () => Navigator.of(ctx).pop(_ProgramEdit.save), child: const Text('Save')),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('reset-to-program'),
              onPressed: () => Navigator.of(ctx).pop(_ProgramEdit.reset),
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Reset to program'),
            ),
            const SizedBox(height: 12),
            actions,
          ],
        ),
      )),
    ),
  );
  final repo = ref.read(routineRepositoryProvider);
  switch (action) {
    case _ProgramEdit.save:
      final range = RepRange(min, max);
      final keepOverride = e.overrideRepMin != null || range != base;
      await repo.setProgramOverrides(e.id, range: keepOverride ? range : null, targetSets: sets, restSeconds: rest);
    case _ProgramEdit.reset:
      await repo.resetToProgram(e, program);
    case final _RowAction a:
      return a;
    default:
  }
  return null;
}

/// Prescription from the program for a routine row: per-slot sets × reps, warm-ups, rest, and where
/// the exercise sits in the program (its own exercise, a listed substitution, your swap).
class _ProgramRowInfo extends ConsumerWidget {
  const _ProgramRowInfo({required this.row});
  final RoutineExercise row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = ref.watch(programProvider).value;
    if (program == null) return const SizedBox.shrink();
    final override = row.overrideRepMin != null && row.overrideRepMax != null ? RepRange(row.overrideRepMin!, row.overrideRepMax!) : null;
    final pres = [
      for (final p in prescribeSets(program: program, slotIds: decodeSlots(row.programSlots), sets: row.targetSets))
        override == null ? p : p.withRange(override),
    ];
    final parts = <String>[];
    for (final p in pres) {
      final label = '${p.repRange.min == p.repRange.max ? p.repRange.min : p.repRange}';
      if (parts.isNotEmpty && parts.last.endsWith('× $label')) {
        final n = int.parse(parts.last.split('×').first.trim()) + 1;
        parts[parts.length - 1] = '$n × $label';
      } else {
        parts.add('1 × $label');
      }
    }
    final first = program.slot(decodeSlots(row.programSlots).first);
    final relation = switch (row.programRelation) {
      'substitution' => 'substitution for ${row.programExercise}',
      'swap' => 'your swap for ${row.programExercise}',
      'extra' => 'not in the program (uses ${first?.exercise} prescription)',
      _ => row.programExercise == null ? 'program' : 'program: ${row.programExercise}',
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        '${parts.join(' + ')} reps · warm-up ${first?.warmupSets} · rest ${first?.rest?.text ?? 'none (superset)'}',
        style: TextStyle(color: AppColors.textSecondary),
      ),
      Text(
        'Effort ${pres.map((p) => p.targetRir == null ? '–' : (p.targetRir == 0 ? 'F' : 'RIR ${p.targetRir}')).join(' / ')}',
        style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.accent),
      ),
      Text(override == null ? relation : '$relation · your rep range $override',
          style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textTertiary)),
    ]);
  }
}
