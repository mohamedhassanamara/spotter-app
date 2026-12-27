import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';
import '../../../core/domain/dates.dart';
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
    final sessions = ref.watch(historyProvider).value?.sessions ?? const [];
    final lastDone = <int, DateTime>{for (final s in sessions) ?s.routineId: s.startedAt};
    final nextId = nextRoutine(routines.value ?? const [], sessions.reversed.where((s) => s.routineId != null).firstOrNull?.routineId)?.routine.id;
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
      // Both segments stay alive: the Library keeps its search and filters while you look at routines. Switching is the same
      // fade-through as between tabs.
      body: FadeBranches(currentIndex: _segment, children: [
      AsyncBody(
        value: routines,
        builder: (list) => ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.paddingOf(context).bottom),
          children: [
            // A running workout comes first; otherwise the two ways to train without a routine, side by side and quiet (the routines
            // below are the main thing).
            Reveal(
              child: active == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      // Builder: the logger grows out of this row.
                      child: Builder(
                        builder: (context) => ListCard(children: [
                          ListRow(
                            leading: const IconChip(icon: Icons.play_arrow_rounded, size: 34),
                            title: Text('Resume ${active.session.name}', style: TextStyle(color: AppColors.primary)),
                            subtitle: const Text('Your workout is still running'),
                            onTap: () => startWorkout(context, ref),
                          ),
                        ]),
                      ),
                    ),
            ),
            Row(children: [
              if (active == null) ...[
                Expanded(
                  child: Builder(
                    builder: (context) => _QuickTile(
                      key: const ValueKey('train-empty'),
                      icon: Icons.bolt_rounded,
                      color: AppColors.primary,
                      label: 'Empty workout',
                      semanticLabel: 'Start empty workout',
                      onTap: () => startWorkout(context, ref),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: _QuickTile(
                  key: const ValueKey('train-log-past'),
                  icon: Icons.history_rounded,
                  color: AppColors.textSecondary,
                  label: active == null ? 'Log a past one' : 'Log a past workout',
                  semanticLabel: 'Log a past workout',
                  onTap: () => context.push(Routes.logPast(ref.read(clockProvider)())),
                ),
              ),
            ]),
            SectionHeader(
              'Routines',
              trailing: list.isEmpty
                  ? null
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      TextButton(key: const ValueKey('train-plans'), onPressed: () => showPlanSheet(context, ref), child: const Text('Plans')),
                      TextButton.icon(
                        key: const ValueKey('train-new'),
                        onPressed: () => _newRoutine(context, ref),
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: const Text('New'),
                      ),
                    ]),
            ),
            Reveal(child: list.isNotEmpty ? null :
              Column(children: [
                const EmptyState(
                  icon: Icons.view_list_rounded,
                  title: 'No routines yet',
                  message: 'Take one of my plans and make it yours, or build a routine from scratch.',
                ),
                SButton(key: const ValueKey('train-plans'), label: 'See the plans', onPressed: () => showPlanSheet(context, ref)),
                const SizedBox(height: 10),
                SButton(key: const ValueKey('train-new'), label: 'Build my own', variant: SButtonVariant.secondary, onPressed: () => _newRoutine(context, ref)),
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
                          isNext: active == null && list[i].routine.id == nextId,
                          lastDone: lastDone[list[i].routine.id],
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

/// A quiet way in, half a row wide.
class _QuickTile extends StatelessWidget {
  const _QuickTile({super.key, required this.icon, required this.color, required this.label, required this.semanticLabel, required this.onTap});
  final IconData icon;
  final Color color;
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: onTap,
        semanticLabel: semanticLabel,
        child: Row(children: [
          IconChip(icon: icon, color: color, size: 32),
          const SizedBox(width: 10),
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 15, color: context.tokens.text))),
        ]),
      );
}

/// "Today", "Yesterday", "4 days ago", "3 weeks ago".
String lastDoneText(DateTime at, DateTime now) {
  final days = dateOnly(now).difference(dateOnly(at)).inHours / 24;
  final d = days.round();
  return switch (d) {
    <= 0 => 'today',
    1 => 'yesterday',
    < 14 => '$d days ago',
    _ => '${d ~/ 7} weeks ago',
  };
}

class _RoutineCard extends ConsumerWidget {
  const _RoutineCard({
    required this.routine,
    required this.index,
    required this.names,
    required this.thumbs,
    required this.canStart,
    required this.isNext,
    required this.lastDone,
  });
  final RoutineWithExercises routine;
  final int index;
  final List<({String id, String name})> names;

  /// The exercises the library knows (for the thumbnail strip).
  final List<ExerciseInfo> thumbs;
  final bool canStart;

  /// The one whose turn it is: marked, with the screen's one solid button.
  final bool isNext;
  final DateTime? lastDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final start = canStart && names.isNotEmpty ? () => startWorkout(context, ref, routine: routine) : null;
    final count = '${names.length} exercise${names.length == 1 ? '' : 's'}';
    final last = lastDone == null ? null : 'done ${lastDoneText(lastDone!, ref.watch(clockProvider)())}';
    final button = AnimatedOpacity(
      opacity: start == null ? 0.4 : 1,
      duration: motion(context, Motion.medium),
      child: Pressable(
        onTap: start,
        haptic: true,
        semanticLabel: 'Start ${routine.routine.name}',
        child: ExcludeSemantics(
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: isNext ? Alignment.center : null,
            decoration: BoxDecoration(color: isNext ? t.mint : t.mint.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(Radii.control)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.play_arrow_rounded, color: isNext ? t.onMint : t.mint, size: 22),
              const SizedBox(width: 6),
              Text('Start', style: AppType.title.copyWith(fontSize: 16, color: isNext ? t.onMint : t.mint)),
            ]),
          ),
        ),
      ),
    );
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
      borderColor: isNext ? t.mint : null,
      onTap: () => context.push(Routes.routine(routine.routine.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (isNext) SLabel('Next up', color: t.mint),
                  Text(routine.routine.name, style: AppType.titleL.copyWith(fontSize: 22)),
                  const SizedBox(height: 2),
                  Text([count, ?last].join(' · '), style: AppType.caption.copyWith(fontSize: 13, color: t.textSecondary)),
                ]),
              ),
              // The handle to reorder routines: at the trailing edge, where a thumb rests.
              ReorderableDragStartListener(
                index: index,
                child: SizedBox(width: 40, height: 44, child: Icon(Icons.drag_indicator_rounded, color: t.textTertiary, size: 22)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(
              names.isEmpty ? 'No exercises yet. Tap to add some.' : [for (final n in names) n.name].join(' · '),
              key: ValueKey('preview-${routine.routine.id}'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.bodyS.copyWith(color: t.textSecondary),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: isNext
                ? button
                : Row(children: [
                    Expanded(child: Align(alignment: Alignment.centerLeft, child: thumbs.isEmpty ? null : ExerciseThumbStrip(exercises: thumbs, size: 36, max: 4))),
                    button,
                  ]),
          ),
        ],
      ),
    );
  }
}
