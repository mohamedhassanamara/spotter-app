import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../program/data/starter_plan_installer.dart';
import '../../program/domain/starter_plans.dart';
import '../../program/presentation/plan_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/routine_repository.dart';
import '../../library/presentation/library_screen.dart';
import 'workout_actions.dart';

class TrainScreen extends ConsumerStatefulWidget {
  const TrainScreen({super.key});

  @override
  ConsumerState<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends ConsumerState<TrainScreen> {
  /// 0 = Routines, 1 = Library.
  var _segment = 0;

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final routines = ref.watch(routinesProvider);
    final active = ref.watch(activeSessionProvider).value;
    final history = ref.watch(historyProvider).value;
    final catalog = ref.watch(catalogProvider).value ?? const {};
    return Scaffold(
      appBar: AppBar(
        title: const Text('Train'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            // The app's own segmented control: the mint thumb slides to the chosen segment on the spring.
            child: SSegmented<int>(
              segments: const [
                SSegment(0, 'My plan', key: ValueKey('train-seg-routines')),
                SSegment(1, 'Exercises', key: ValueKey('train-seg-library')),
              ],
              selected: _segment,
              onChanged: (v) => setState(() => _segment = v),
            ),
          ),
        ),
      ),
      // Both segments stay alive: the Library keeps its search and filters while you look at routines. Switching is the same
      // fade-through as between tabs.
      body: FadeBranches(currentIndex: _segment, children: [
      AsyncBody(
        value: routines,
        builder: (list) => ListView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            Reveal(
              child: active == null
                  ? null
                  : Builder(
                      builder: (context) => Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: BigButton(key: const ValueKey('train-resume'), label: 'Back to ${active.session.name}', onPressed: () => startWorkout(context, ref)),
                      ),
                    ),
            ),
            Reveal(
              child: list.isNotEmpty
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('No plan yet', style: AppType.displayXL.copyWith(height: 0.98)),
                        const SizedBox(height: 8),
                        Text('A plan is a few workouts I take you through in turn.', style: AppType.body.copyWith(color: context.tokens.textSecondary)),
                        const SizedBox(height: 20),
                        BigButton(key: const ValueKey('train-choose-plan'), label: 'Choose a plan', onPressed: () => showPlanSheet(context, ref)),
                      ]),
                    ),
            ),
            if (list.isNotEmpty)
              HeldOrder<RoutineWithExercises>(items: list, idOf: (r) => r.routine.id, onReorder: (next) => ref.read(routineRepositoryProvider).reorderRoutines([for (final r in next) r.routine.id]), builder: (context, list, reorder) => ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorderItem: (from, to) {
                  final next = [...list];
                  next.insert(to, next.removeAt(from));
                  reorder(next);
                },
                children: [
                  for (var i = 0; i < list.length; i++)
                    KeyedSubtree(
                      key: ValueKey(list[i].routine.id),
                      child: FadeSlideIn(
                        index: i,
                        child: _RoutineRow(
                          routine: list[i],
                          index: i,
                          first: i == 0,
                          next: list.length > 1 && active == null && list[i].routine.id == nextRoutine(list, history?.sessions.reversed.where((s) => s.routineId != null).firstOrNull?.routineId)?.routine.id,
                          names: [for (final e in list[i].exercises) e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId],
                          last: history?.sessions.reversed.where((s) => s.routineId == list[i].routine.id).firstOrNull?.startedAt,
                          canStart: active == null,
                        ),
                      ),
                    ),
                ],
              )),
            const SizedBox(height: 28),
            Rows(children: [
              PlainRow(
                key: const ValueKey('train-new-routine'),
                leadingWidth: 44,
leading: Icon(Icons.add_rounded),
                title: 'New workout',
                onTap: () => _newRoutine(context, ref),
              ),
              if (list.isNotEmpty)
                PlainRow(
                  key: const ValueKey('train-plans'),
                  leadingWidth: 44,
leading: Icon(Icons.auto_stories_outlined),
                  title: 'Add a ready-made plan',
                  onTap: () => showPlanSheet(context, ref),
                ),
              if (active == null)
                // Builder: the logger grows out of this row.
                Builder(
                  builder: (context) => PlainRow(
                    key: const ValueKey('train-empty'),
                    leadingWidth: 44,
leading: Icon(Icons.play_arrow_rounded),
                    title: 'Start an empty workout',
                    onTap: () => startWorkout(context, ref),
                  ),
                ),
              PlainRow(
                key: const ValueKey('train-log-past'),
                leadingWidth: 44,
leading: Icon(Icons.history_rounded),
                title: 'Log a past workout',
                onTap: () => context.push(Routes.logPast(ref.read(clockProvider)())),
              ),
            ]),
          ],
        ),
      ),
      const LibraryScreen(embedded: true),
      ]),
    );
  }

  Future<void> _newRoutine(BuildContext context, WidgetRef ref) async {
    final name = await promptText(context, title: 'Name of the workout', hint: 'Push, Legs, Monday…');
    if (name == null || name.trim().isEmpty) return;
    final id = await ref.read(routineRepositoryProvider).create(name);
    if (context.mounted) context.push(Routes.routine(id));
  }
}

/// Spotter's own plans: read one, add it. Nothing you have is replaced.
Future<void> showPlanSheet(BuildContext context, WidgetRef ref) async {
  final plan = await showAppSheet<StarterPlan>(
    context: context,
    builder: (context) => AppSheet(title: 'Plans', subtitle: 'They become your own: change anything.', maxHeightFactor: 0.9, children: [
      for (final p in StarterPlan.all)
        Padding(
          padding: const EdgeInsets.only(bottom: 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PlanOutline(plan: p),
            SButton(key: ValueKey('add-${p.id}'), label: 'Add, ${p.daysText}', variant: SButtonVariant.secondary, onPressed: () => Navigator.of(context).pop(p)),
          ]),
        ),
    ]),
  );
  if (plan == null) return;
  await StarterPlanInstaller(ref.read(databaseProvider)).install(plan, now: ref.read(clockProvider)());
  Haptics.success();
}

/// One workout of the plan: its name, what is in it, when it was last done, and Start. On the ground, a hairline between.
class _RoutineRow extends ConsumerWidget {
  const _RoutineRow({required this.routine, required this.index, required this.first, required this.next, required this.names, required this.last, required this.canStart});
  final RoutineWithExercises routine;
  final int index;
  final bool first;

  /// The one whose turn it is: its button is the filled one.
  final bool next;
  final List<String> names;
  final DateTime? last;
  final bool canStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final now = ref.watch(clockProvider)();
    final days = last == null ? null : dateOnly(now).difference(dateOnly(last!)).inDays;
    final when = switch (days) { null => null, 0 => 'Done today', 1 => 'Done yesterday', < 7 => 'Done $days days ago', _ => 'Done ${DateFormat('d MMM').format(last!)}' };
    return Pressable(
      onTap: () => context.push(Routes.routine(routine.routine.id)),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: AppColors.outline))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(routine.routine.name, style: AppType.titleL.copyWith(color: t.text)),
              const SizedBox(height: 4),
              Text(names.isEmpty ? 'Empty. Tap to add exercises.' : names.join(', '), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(height: 1.4, color: t.textSecondary)),
              if (when != null || next)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text([if (next) 'Up next', ?when].join(', ').replaceFirst(', Done', ', done'), style: AppType.bodyS.copyWith(color: next ? t.text : t.textTertiary)),
                ),
            ]),
          ),
          const SizedBox(width: 12),
          // Builder: the logger grows out of this button.
          Builder(
            builder: (context) => SButton(
              key: ValueKey('start-${routine.routine.id}'),
              label: 'Start',
              compact: true,
              expand: false,
              variant: next ? SButtonVariant.primary : SButtonVariant.secondary,
              onPressed: canStart && names.isNotEmpty ? () => startWorkout(context, ref, routine: routine) : null,
            ),
          ),
          ReorderableDragStartListener(
            index: index,
            child: Semantics(label: 'Move ${routine.routine.name}', child: SizedBox(width: 36, height: 44, child: Icon(Icons.drag_handle_rounded, color: t.textTertiary, size: 22))),
          ),
        ]),
      ),
    );
  }
}
