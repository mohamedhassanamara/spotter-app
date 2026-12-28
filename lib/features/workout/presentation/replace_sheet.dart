import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../../library/domain/exercise_filter.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/domain/name_resolver.dart';
import '../../library/domain/similar_exercises.dart';
import '../../library/presentation/exercise_thumb.dart';
import '../../program/data/program_repository.dart';
import '../../program/domain/program.dart';
import '../data/routine_repository.dart';
import '../domain/set_targets.dart';

/// The program's exercise and its listed substitutions, resolved to library exercises (null = not in the library).
List<(String, ExerciseInfo?)> programOptions(ProgramSlot? slot, Iterable<ExerciseInfo> catalog) {
  final resolver = ExerciseNameResolver(catalog);
  return [for (final o in <String>[if (slot != null) slot.exercise, ...?slot?.substitutions]) (o, resolver.resolve(o)?.exercise)];
}

/// What may stand in for a routine's exercise: its own replacements, else the ones its program lists.
List<ExerciseInfo> replacementsOf(RoutineExercise row, Program? program, Map<String, ExerciseInfo> catalog) {
  final own = decodeAlternatives(row.alternatives);
  if (row.alternatives != null) return [for (final id in own) ?catalog[id]];
  final slot = decodeSlots(row.programSlots).map((id) => program?.slot(id)).nonNulls.firstOrNull;
  if (slot == null) return const [];
  final seen = <String>{row.exerciseId};
  return [for (final (_, info) in programOptions(slot, catalog.values)) if (info != null && seen.add(info.id)) info];
}

/// The same for the exercise of a running workout, with the way back to the routine's own exercise first once it was replaced. An exercise
/// that came from no routine takes the replacements it has in any of them.
List<ExerciseInfo> replacementsInWorkout(SessionExercise ex, List<RoutineWithExercises> routines, Program? program, Map<String, ExerciseInfo> catalog) {
  final rows = [for (final r in routines) ...r.exercises];
  final row = rows.where((r) => r.id == ex.routineExerciseId).firstOrNull ??
      rows.where((r) => r.exerciseId == ex.exerciseId && r.alternatives != null).firstOrNull;
  if (row == null) return const [];
  return [
    for (final e in [?catalog[row.exerciseId], ...replacementsOf(row, program, catalog)])
      if (e.id != ex.exerciseId) e,
  ];
}

/// "Replace": the exercise's own replacements first, then others for the same muscles, then the whole library. Returns the chosen
/// exercise's id, or null when cancelled.
Future<String?> pickReplacement(
  BuildContext context,
  WidgetRef ref, {
  required String name,
  required ExerciseInfo? current,
  required List<ExerciseInfo> own,
  Set<String> exclude = const {},
}) async {
  final all = ref.read(catalogProvider).value ?? const <String, ExerciseInfo>{};
  final similar = current == null
      ? const <ExerciseInfo>[]
      : similarExercises(current, all.values, known: _known(ref), exclude: {...exclude, for (final e in own) e.id}, limit: own.isEmpty ? 6 : 4);
  if (own.isEmpty && similar.isEmpty) return context.push<String>(Routes.pickExercise);
  final picked = await showAppSheet<String>(
    context: context,
    useSafeArea: true,
    builder: (ctx) {
      Widget row(ExerciseInfo e) => ExercisePickRow(key: ValueKey('pick-${e.id}'), exercise: e, onTap: () => Navigator.of(ctx).pop(e.id));
      return AppSheet(title: 'Replace $name', subtitle: 'Same sets and reps, on something else.', children: [
        if (own.isNotEmpty) ...[
          const SheetLabel('Your replacements'),
          for (final e in own) row(e),
          const SizedBox(height: 10),
        ],
        if (similar.isNotEmpty) ...[
          const SheetLabel('Same muscles'),
          for (final e in similar) row(e),
          const SizedBox(height: 10),
        ],
        SButton(
          key: const ValueKey('search-library'),
          label: 'Search the library',
          icon: Icons.search_rounded,
          variant: SButtonVariant.secondary,
          onPressed: () => Navigator.of(ctx).pop('__search__'),
        ),
      ]);
    },
  );
  if (picked == null || !context.mounted) return null;
  return picked == '__search__' ? context.push<String>(Routes.pickExercise) : picked;
}

/// Choose replacements for [of]: tick as many as you like. Returns the new list (what was there keeps its order), or null when cancelled.
Future<List<String>?> chooseReplacements(BuildContext context, WidgetRef ref, {required ExerciseInfo of, required String name, required List<String> chosen}) async {
  final all = ref.read(catalogProvider).value ?? const <String, ExerciseInfo>{};
  final similar = similarExercises(of, all.values, known: _known(ref), exclude: {...chosen}, limit: 8);
  final picked = [...chosen];
  final shown = [for (final id in chosen) ?all[id], ...similar];
  final result = await showAppSheet<Object>(
    context: context,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      // Done stays in reach below the list.
      builder: (ctx, setState) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(child: AppSheet(maxHeightFactor: 0.8, title: 'When it’s taken', subtitle: 'What could you do instead of $name? Tick what your gym has.', children: [
        for (final e in shown)
          ExercisePickRow(
            key: ValueKey('tick-${e.id}'),
            exercise: e,
            ticked: picked.contains(e.id),
            onTap: () => setState(() {
              if (!picked.remove(e.id)) picked.add(e.id);
            }),
          ),
        const SizedBox(height: 10),
        SButton(
          key: const ValueKey('search-library'),
          label: 'Search the library',
          icon: Icons.search_rounded,
          variant: SButtonVariant.secondary,
          onPressed: () => Navigator.of(ctx).pop('__search__'),
        ),
        ])),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: SButton(key: const ValueKey('replacements-done'), label: 'Done', onPressed: () => Navigator.of(ctx).pop(picked)),
        ),
      ]),
    ),
  );
  if (result is List<String>) return result;
  if (result == null || !context.mounted) return null;
  final more = await context.push<List<String>>(Routes.pickExercises);
  // Back from the library with nothing: what was ticked before still counts.
  return {...picked, ...?more}.where((id) => id != of.id).toList();
}

Set<String> _known(WidgetRef ref) =>
    {for (final r in ref.read(routinesProvider).value ?? const <RoutineWithExercises>[]) for (final e in r.exercises) e.exerciseId};

class SheetLabel extends StatelessWidget {
  const SheetLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Text(text, style: AppType.title.copyWith(fontSize: 15, color: context.tokens.textSecondary)),
      );
}

/// An exercise to choose in a sheet: its picture, its whole name, what it needs. With [ticked] it is one of several.
class ExercisePickRow extends StatelessWidget {
  const ExercisePickRow({super.key, required this.exercise, required this.onTap, this.ticked});
  final ExerciseInfo exercise;
  final VoidCallback onTap;
  final bool? ticked;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, on = ticked ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pressable(
        onTap: onTap,
        haptic: true,
        scale: 0.98,
        child: Semantics(
          button: true,
          checked: ticked,
          child: AnimatedContainer(
            duration: motion(context, Motion.fast),
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
            decoration: BoxDecoration(
              color: on ? t.mint.withValues(alpha: 0.12) : t.raised,
              borderRadius: BorderRadius.circular(Radii.control),
              border: Border.all(color: on ? t.mint : Colors.transparent, width: 1.5),
            ),
            child: Row(children: [
              ExerciseThumb(exercise: exercise, size: 46, radius: 10),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(exercise.name, style: AppType.title.copyWith(fontSize: 15, height: 1.2, color: t.text)),
                  const SizedBox(height: 2),
                  Text(equipmentLabelOf(exercise), style: AppType.caption.copyWith(fontSize: 13, color: t.textSecondary)),
                ]),
              ),
              const SizedBox(width: 10),
              Icon(
                ticked == null ? Icons.swap_horiz_rounded : (on ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded),
                color: ticked == null || on ? t.mint : t.textTertiary,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
