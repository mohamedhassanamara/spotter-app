import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';
import '../../../core/motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/controls.dart';
import '../../../core/ui/pressable.dart';
import '../../../core/ui/smooth.dart';
import '../../../core/ui/surfaces.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/presentation/exercise_thumb.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/routine_repository.dart';
import '../../library/presentation/library_screen.dart';
import '../../program/data/starter_plan_installer.dart';
import '../../program/domain/starter_plans.dart';
import '../../program/presentation/plan_picker.dart';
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
                SSegment(0, 'Routines', key: ValueKey('train-seg-routines')),
                SSegment(1, 'Library', key: ValueKey('train-seg-library')),
              ],
              selected: _segment,
              onChanged: (v) => setState(() => _segment = v),
            ),
          ),
        ),
      ),
      floatingActionButton: _segment == 1
          ? null
          // Lifted clear of the floating tab bar (the scaffold only knows about the home indicator).
          : Padding(
              padding: EdgeInsets.only(bottom: (MediaQuery.paddingOf(context).bottom - MediaQuery.viewPaddingOf(context).bottom).clamp(0.0, double.infinity)),
              child: FloatingActionButton.extended(
                onPressed: () => _newRoutine(context, ref),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Routine'),
              ),
            ),
      // Both segments stay alive: the Library keeps its search and filters while you look at routines. Switching is the same
      // fade-through as between tabs.
      body: FadeBranches(currentIndex: _segment, children: [
      AsyncBody(
        value: routines,
        builder: (list) => ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.paddingOf(context).bottom),
          children: [
            // The two ways to train without a routine, as one quiet card (the routines below are the main thing).
            ListCard(children: [
              // Builder: the logger grows out of this row.
              Builder(
                builder: (context) => Swap(
                  id: active != null,
                  child: active != null
                      ? ListRow(
                          leading: const IconChip(icon: Icons.play_arrow_rounded, size: 34),
                          title: Text('Resume ${active.session.name}', style: TextStyle(color: AppColors.primary)),
                          subtitle: const Text('Your workout is still running'),
                          onTap: () => startWorkout(context, ref),
                        )
                      : ListRow(
                          leading: const IconChip(icon: Icons.bolt_rounded, size: 34),
                          title: const Text('Start empty workout'),
                          subtitle: const Text('Add exercises as you go'),
                          onTap: () => startWorkout(context, ref),
                        ),
                ),
              ),
              ListRow(
                key: const ValueKey('train-log-past'),
                leading: IconChip(icon: Icons.history_rounded, color: AppColors.textSecondary, size: 34),
                title: const Text('Log a past workout'),
                subtitle: const Text('For a session you did not track'),
                onTap: () => context.push(Routes.logPast(ref.read(clockProvider)())),
              ),
            ]),
            SectionHeader('Routines', trailing: list.isEmpty ? null : TextButton(key: const ValueKey('train-plans'), onPressed: () => showPlanSheet(context, ref), child: const Text('Ready-made plans'))),
            Reveal(child: list.isNotEmpty ? null :
              Column(children: [
                const EmptyState(
                  icon: Icons.view_list_rounded,
                  title: 'No routines yet',
                  message: 'Take one of my plans and make it yours, or build a routine from scratch.',
                ),
                SButton(key: const ValueKey('train-plans'), label: 'See the plans', onPressed: () => showPlanSheet(context, ref)),
              ])),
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
                    Padding(
                      key: ValueKey(list[i].routine.id),
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FadeSlideIn(
                        index: i,
                        child: _RoutineCard(
                          routine: list[i],
                          index: i,
                          names: [for (final e in list[i].exercises) (id: e.exerciseId, name: e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId)],
                          thumbs: [for (final e in list[i].exercises) ?catalog[e.exerciseId]],
                          canStart: active == null,
                        ),
                      ),
                    ),
                ],
              )),
          ],
        ),
      ),
      const LibraryScreen(embedded: true),
      ]),
    );
  }

  Future<void> _newRoutine(BuildContext context, WidgetRef ref) async {
    final name = await promptText(context, title: 'New routine', hint: 'e.g. Push A');
    if (name == null || name.trim().isEmpty) return;
    final id = await ref.read(routineRepositoryProvider).create(name);
    if (context.mounted) context.push(Routes.routine(id));
  }
}

/// Spotter's own plans: read one, add it. Nothing you have is replaced.
Future<void> showPlanSheet(BuildContext context, WidgetRef ref) async {
  final plan = await showAppSheet<StarterPlan>(
    context: context,
    builder: (context) => AppSheet(title: 'Ready-made plans', subtitle: 'They become your own: change anything.', maxHeightFactor: 0.9, children: [
      for (final p in StarterPlan.all)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            color: context.tokens.raised,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PlanOutline(plan: p),
              const SizedBox(height: 8),
              SButton(key: ValueKey('add-${p.id}'), label: 'Add, ${p.daysText}', onPressed: () => Navigator.of(context).pop(p)),
            ]),
          ),
        ),
    ]),
  );
  if (plan == null) return;
  await StarterPlanInstaller(ref.read(databaseProvider)).install(plan, now: ref.read(clockProvider)());
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${plan.name} added to your routines')));
}

class _RoutineCard extends ConsumerWidget {
  const _RoutineCard({required this.routine, required this.index, required this.names, required this.thumbs, required this.canStart});
  final RoutineWithExercises routine;
  final int index;
  final List<({String id, String name})> names;

  /// The exercises the library knows (for the thumbnail strip).
  final List<ExerciseInfo> thumbs;
  final bool canStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final start = canStart && names.isNotEmpty ? () => startWorkout(context, ref, routine: routine) : null;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
      onTap: () => context.push(Routes.routine(routine.routine.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(routine.routine.name, style: AppType.titleL.copyWith(fontSize: 22)),
                  const SizedBox(height: 2),
                  Text('${names.length} exercises', style: AppType.caption.copyWith(fontSize: 13, color: t.textSecondary)),
                ]),
              ),
              if (thumbs.isNotEmpty) ExerciseThumbStrip(exercises: thumbs, size: 38, max: 4),
              // The handle to reorder routines: at the trailing edge, where a thumb rests.
              ReorderableDragStartListener(
                index: index,
                child: SizedBox(width: 40, height: 44, child: Icon(Icons.drag_indicator_rounded, color: t.textTertiary, size: 22)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: names.isEmpty
                ? Text('No exercises yet — tap to edit.', style: AppType.bodyS.copyWith(color: t.textSecondary))
                // The preview is plain text: the whole card opens the routine, whose details page opens each exercise.
                : Wrap(
                    children: [
                      for (final (i, n) in names.indexed)
                        Padding(
                          key: ValueKey('preview-${routine.routine.id}-${n.id}'),
                          padding: const EdgeInsets.symmetric(vertical: 1),
                          child: Text(i + 1 < names.length ? '${n.name} · ' : n.name, style: AppType.bodyS.copyWith(color: t.textSecondary)),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          // Start: the full width of the card, in a mint tint (one solid mint button per screen is enough; here there is one per routine).
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: AnimatedOpacity(
              opacity: start == null ? 0.4 : 1,
              duration: motion(context, Motion.medium),
              child: Pressable(
                onTap: start,
                haptic: true,
                semanticLabel: 'Start ${routine.routine.name}',
                child: ExcludeSemantics(
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: t.mint.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(Radii.control)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.play_arrow_rounded, color: t.mint, size: 22),
                      const SizedBox(width: 6),
                      Text('Start', style: AppType.title.copyWith(fontSize: 16, color: t.mint)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
