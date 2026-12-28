import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/training.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/presentation/exercise_thumb.dart';
import '../../program/data/program_repository.dart' show decodeSlots;
import '../data/routine_repository.dart';
import '../domain/set_targets.dart';
import 'replace_sheet.dart';

/// "4–6", or "20" when there is nothing to choose.
String repsText(RepRange r) => r.min == r.max ? '${r.min}' : '$r';

/// "to failure", "2 left in the tank".
String effortText(int rir) => rir == 0 ? 'to failure' : '$rir left in the tank';

/// The effort of all of [sets] in a few words: "to failure", "0–2 left in the tank".
String effortOf(List<PlannedSet> sets) {
  final rirs = {for (final s in sets) s.rir}.toList()..sort();
  return rirs.length == 1 ? effortText(rirs.single) : '${rirs.first}–${rirs.last} left in the tank';
}

/// Alike in everything, side by side: one line of the editor.
class _Block {
  _Block(this.count, this.set);
  int count;
  PlannedSet set;

  static List<_Block> of(List<PlannedSet> sets) {
    final out = <_Block>[];
    for (final s in sets) {
      out.isNotEmpty && out.last.set == s ? out.last.count++ : out.add(_Block(1, s));
    }
    return out;
  }
}

/// Everything about one exercise of a routine: its sets, what may replace it, rest, warm-ups and the superset. Every change is kept at once;
/// there is nothing to save or lose.
Future<void> editRoutineExercise(BuildContext context, {required int routineId, required int rowId}) => showAppSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (_) => _ExerciseSheet(routineId: routineId, rowId: rowId),
    );

class _ExerciseSheet extends ConsumerStatefulWidget {
  const _ExerciseSheet({required this.routineId, required this.rowId});
  final int routineId, rowId;

  @override
  ConsumerState<_ExerciseSheet> createState() => _ExerciseSheetState();
}

class _ExerciseSheetState extends ConsumerState<_ExerciseSheet> {
  static const _maxSets = 10;

  /// The usual rep ranges, one tap each. The ± below reach everything else.
  static const _ranges = [(4, 6), (6, 8), (8, 10), (8, 12), (10, 12), (12, 15), (10, 10), (20, 20)];

  /// The sets as they stand here, once touched: the row follows a moment later.
  List<_Block>? _blocks;
  int? _open;
  int? _rest, _warmups;

  RoutineRepository get _repo => ref.read(routineRepositoryProvider);

  Future<void> _saveSets(RoutineExercise row, {int? warmups}) =>
      _repo.setTargets(row, [for (final b in _blocks!) ...List.filled(b.count, b.set)], warmups: warmups);

  void _change(RoutineExercise row, List<_Block> blocks, VoidCallback change, {required int warmups}) {
    setState(() {
      _blocks = blocks;
      change();
    });
    // A row that still followed its program follows its own sets from here on: its warm-ups go along.
    _saveSets(row, warmups: row.setTargets == null && row.programSlots != null ? warmups : null);
  }

  Future<void> _replaceMain(RoutineExercise row, ExerciseInfo info, Map<String, ExerciseInfo> catalog) async {
    final program = await ref.read(programProvider.future);
    await _repo.replaceExercise(row, info, program: program, catalog: catalog.values);
  }

  Future<void> _setReplacements(RoutineExercise row, List<String> ids) => _repo.setAlternatives(row, ids);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final routine = (ref.watch(routinesProvider).value ?? const <RoutineWithExercises>[]).where((r) => r.routine.id == widget.routineId).firstOrNull;
    final row = routine?.exercises.where((e) => e.id == widget.rowId).firstOrNull;
    final catalog = ref.watch(catalogProvider).value ?? const <String, ExerciseInfo>{};
    final program = ref.watch(programProvider).value;
    if (routine == null || row == null) return const SizedBox(height: 120);
    final info = catalog[row.exerciseId], name = row.displayName ?? info?.name ?? row.exerciseId;
    final plan = routineTargets(row, program, compound: info?.isCompound ?? false);
    final blocks = _blocks ?? _Block.of(plan.sets);
    final warmups = _warmups ?? plan.warmups, rest = _rest ?? row.restSeconds;
    final total = blocks.fold(0, (n, b) => n + b.count);
    final own = replacementsOf(row, program, catalog);
    final index = routine.exercises.indexOf(row), next = index + 1 < routine.exercises.length ? routine.exercises[index + 1] : null;
    final linked = next != null && row.supersetGroup != null && row.supersetGroup == next.supersetGroup;
    final fromProgram = decodeSlots(row.programSlots).any((id) => program?.slot(id) != null);

    void change(VoidCallback c) => _change(row, blocks, c, warmups: warmups);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(t.screenMargin, 0, t.screenMargin - 8, 12),
          child: Row(children: [
            if (info != null)
              Pressable(
                onTap: () => context.push(Routes.exercise(row.exerciseId)),
                semanticLabel: 'How to do it',
                child: ExerciseThumb(exercise: info, size: 52, radius: 12),
              ),
            const SizedBox(width: 12),
            Expanded(child: Text(name, style: AppType.titleL.copyWith(fontSize: 20, height: 1.15))),
            IconButton(key: const ValueKey('sheet-close'), tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: t.textSecondary)),
          ]),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SheetLabel('Sets'),
              for (final (i, b) in blocks.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _BlockCard(
                    key: ValueKey('block-$i'),
                    index: i,
                    block: b,
                    open: _open == i,
                    ranges: _ranges,
                    onOpen: () => setState(() => _open = _open == i ? null : i),
                    canAdd: total < _maxSets,
                    onCount: (n) => change(() => b.count = n),
                    onSet: (s) => change(() => b.set = s),
                    onRemove: blocks.length == 1
                        ? null
                        : () {
                            setState(() => _open = null);
                            change(() => blocks.removeAt(i));
                          },
                  ),
                ),
              if (total < _maxSets) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 6),
                  child: Text('Then add', style: AppType.caption.copyWith(fontSize: 13, color: t.textSecondary)),
                ),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final reps in const [20, 10])
                    SChip(
                      key: ValueKey('add-1x$reps'),
                      label: Text('1 × $reps', style: TextStyle(color: t.text)),
                      avatar: Icon(Icons.add_rounded, size: 18, color: t.mint),
                      onPressed: () => change(() => blocks.add(_Block(1, PlannedSet(reps, reps, blocks.last.set.rir)))),
                    ),
                  SChip(
                    key: const ValueKey('add-block'),
                    label: Text('Other sets', style: TextStyle(color: t.text)),
                    avatar: Icon(Icons.add_rounded, size: 18, color: t.mint),
                    onPressed: () {
                      final last = blocks.last.set;
                      setState(() => _open = blocks.length);
                      // Something else than what is there, so that it is a block of its own from the start.
                      change(() => blocks.add(_Block(1, last.range == const RepRange(8, 12) ? PlannedSet(12, 15, last.rir) : PlannedSet(8, 12, last.rir))));
                    },
                  ),
                ]),
              ],
              const SizedBox(height: 20),
              const SheetLabel('When it’s taken'),
              if (own.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('Machine busy or broken? Pick what you would do instead, and switch to it in the workout.', style: AppType.bodyS.copyWith(color: t.textSecondary)),
                ),
              for (final e in own)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ReplacementRow(
                    exercise: e,
                    onMain: () => _replaceMain(row, e, catalog),
                    onRemove: () => _setReplacements(row, [for (final x in own) if (x.id != e.id) x.id]),
                  ),
                ),
              if (info != null)
                SButton(
                  key: const ValueKey('add-replacements'),
                  label: own.isEmpty ? 'Choose replacements' : 'Add or change',
                  icon: Icons.swap_horiz_rounded,
                  variant: SButtonVariant.secondary,
                  compact: true,
                  onPressed: () async {
                    final ids = await chooseReplacements(context, ref, of: info, name: name, chosen: [for (final e in own) e.id]);
                    if (ids != null) await _setReplacements(row, ids);
                  },
                ),
              const SizedBox(height: 20),
              const SheetLabel('Rest and warm-up'),
              _Panel(children: [
                _Step(
                  id: 'rest',
                  label: 'Rest after a set',
                  value: rest == 0 ? 'None' : formatClock(Duration(seconds: rest)),
                  onMinus: rest <= 0 ? null : () => _setRest(row, rest - 15),
                  onPlus: rest >= 900 ? null : () => _setRest(row, rest + 15),
                ),
                _Step(
                  id: 'warmups',
                  label: 'Warm-up sets',
                  value: '$warmups',
                  onMinus: warmups == 0 ? null : () => _setWarmups(row, blocks, warmups - 1),
                  onPlus: warmups >= 4 ? null : () => _setWarmups(row, blocks, warmups + 1),
                ),
              ]),
              if (next != null) ...[
                const SizedBox(height: 12),
                _Panel(children: [
                  _SwitchLine(
                    key: ValueKey('link-${row.id}'),
                    title: 'Superset with the next one',
                    subtitle: next.displayName ?? catalog[next.exerciseId]?.name ?? next.exerciseId,
                    on: linked,
                    onTap: () => _repo.toggleSupersetWithNext(row, next, routine.exercises),
                  ),
                ]),
              ],
              const SizedBox(height: 20),
              if (fromProgram) ...[
                SButton(
                  key: const ValueKey('reset-to-program'),
                  label: 'Back to the program',
                  icon: Icons.restart_alt_rounded,
                  variant: SButtonVariant.secondary,
                  compact: true,
                  onPressed: () async {
                    await _repo.resetToProgram(row, program!);
                    if (mounted) setState(() => _blocks = _open = _rest = _warmups = null);
                  },
                ),
                const SizedBox(height: 10),
              ],
              SButton(
                key: ValueKey('remove-${row.id}'),
                label: 'Remove from routine',
                icon: Icons.delete_outline_rounded,
                variant: SButtonVariant.destructive,
                compact: true,
                onPressed: () async {
                  final repo = _repo, messenger = ScaffoldMessenger.of(context);
                  Navigator.of(context).pop();
                  await repo.removeExercise(row.id);
                  messenger
                    ..clearSnackBars()
                    ..showSnackBar(SnackBar(
                      content: Text('$name removed'),
                      action: SnackBarAction(label: 'Undo', onPressed: () => repo.restoreExercise(row)),
                    ));
                },
              ),
            ]),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(t.screenMargin, 8, t.screenMargin, 12),
          child: SButton(key: const ValueKey('exercise-done'), label: 'Done', onPressed: () => Navigator.of(context).pop()),
        ),
      ]),
    );
  }

  void _setRest(RoutineExercise row, int v) {
    final next = v.clamp(0, 900);
    setState(() => _rest = next);
    _repo.updateExercise(row.id, restSeconds: next);
  }

  void _setWarmups(RoutineExercise row, List<_Block> blocks, int v) {
    setState(() {
      _warmups = v;
      _blocks = blocks;
    });
    row.programSlots != null ? _saveSets(row, warmups: v) : _repo.updateExercise(row.id, warmupSets: v);
  }
}

/// One line of sets: "2 × 4–6, to failure". Tapped, it opens into the usual ranges and the ±.
class _BlockCard extends StatelessWidget {
  const _BlockCard({
    super.key,
    required this.index,
    required this.block,
    required this.open,
    required this.ranges,
    required this.onOpen,
    required this.canAdd,
    required this.onCount,
    required this.onSet,
    required this.onRemove,
  });
  final int index;
  final _Block block;
  final bool open, canAdd;
  final List<(int, int)> ranges;
  final VoidCallback onOpen;
  final ValueChanged<int> onCount;
  final ValueChanged<PlannedSet> onSet;
  final VoidCallback? onRemove;

  static const _top = 100;

  // The ends push each other along: 4–6 to 20 is one direction, never stuck.
  void _min(int v) => onSet(block.set.copyWith(min: v.clamp(1, _top), max: v > block.set.max ? v.clamp(1, _top) : null));
  void _max(int v) => onSet(block.set.copyWith(max: v.clamp(1, _top), min: v < block.set.min ? v.clamp(1, _top) : null));

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, s = block.set;
    return AnimatedContainer(
      duration: motion(context, Motion.fast),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: open ? t.mint : Colors.transparent, width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Pressable(
          key: ValueKey('open-block-$index'),
          onTap: onOpen,
          scale: 0.99,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(children: [
              Expanded(
                child: Wrap(spacing: 10, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  RollingText('${block.count} × ${repsText(s.range)}', style: AppType.titleL.copyWith(fontSize: 22, color: t.text, fontFeatures: AppType.tabular)),
                  Text(effortText(s.rir), style: AppType.bodyS.copyWith(color: s.rir == 0 ? AppColors.accent : t.textSecondary)),
                ]),
              ),
              TurnChevron(open: open, color: t.textSecondary),
            ]),
          ),
        ),
        Reveal(
          child: !open
              ? null
              : Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          for (final (lo, hi) in ranges)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _RangeChip(
                                key: ValueKey('range-$index-$lo-$hi'),
                                label: repsText(RepRange(lo, hi)),
                                on: s.min == lo && s.max == hi,
                                onTap: () => onSet(s.copyWith(min: lo, max: hi)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    _Step(id: 'sets-$index', label: 'Sets', value: '${block.count}', onMinus: block.count <= 1 ? null : () => onCount(block.count - 1), onPlus: !canAdd ? null : () => onCount(block.count + 1)),
                    _Step(id: 'min-$index', label: 'Reps, at least', value: '${s.min}', onMinus: s.min <= 1 ? null : () => _min(s.min - 1), onPlus: s.min >= _top ? null : () => _min(s.min + 1)),
                    _Step(id: 'max-$index', label: 'Reps, at most', value: '${s.max}', onMinus: s.max <= 1 ? null : () => _max(s.max - 1), onPlus: s.max >= _top ? null : () => _max(s.max + 1)),
                    _Step(
                      id: 'rir-$index',
                      label: 'Left in the tank',
                      value: s.rir == 0 ? 'None' : '${s.rir}',
                      onMinus: s.rir <= 0 ? null : () => onSet(s.copyWith(rir: s.rir - 1)),
                      onPlus: s.rir >= 5 ? null : () => onSet(s.copyWith(rir: s.rir + 1)),
                    ),
                    if (onRemove != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: ValueKey('remove-block-$index'),
                            onPressed: onRemove,
                            style: TextButton.styleFrom(foregroundColor: t.danger),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            label: Text(block.count == 1 ? 'Remove this set' : 'Remove these sets'),
                          ),
                        ),
                      ),
                  ]),
                ),
        ),
      ]),
    );
  }
}

class _RangeChip extends StatelessWidget {
  const _RangeChip({super.key, required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      haptic: true,
      semanticLabel: '$label reps',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: motion(context, Motion.fast),
          alignment: Alignment.center,
          constraints: const BoxConstraints(minWidth: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: on ? t.mint : t.card, borderRadius: BorderRadius.circular(Radii.pill)),
          child: Text(label, style: AppType.title.copyWith(fontSize: 15, color: on ? t.onMint : t.text, fontFeatures: AppType.tabular)),
        ),
      ),
    );
  }
}

/// A name, and its value between − and +.
class _Step extends StatelessWidget {
  const _Step({required this.id, required this.label, required this.value, required this.onMinus, required this.onPlus});
  final String id, label, value;
  final VoidCallback? onMinus, onPlus;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget button(String which, IconData icon, VoidCallback? onTap) => AnimatedOpacity(
          duration: motion(context, Motion.fast),
          opacity: onTap == null ? 0.35 : 1,
          child: Pressable(
            key: ValueKey('$id-$which'),
            onTap: onTap,
            haptic: true,
            semanticLabel: '$label, $which',
            child: SizedBox.square(
              dimension: 48,
              child: Center(
                child: Container(width: 38, height: 38, decoration: BoxDecoration(shape: BoxShape.circle, color: t.card), child: Icon(icon, size: 20, color: t.mint)),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 8, 2),
      child: Row(children: [
        Expanded(child: Text(label, style: AppType.body.copyWith(fontSize: 15, color: t.text))),
        const SizedBox(width: 8),
        button('minus', Icons.remove_rounded, onMinus),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48),
          child: Text(value, key: ValueKey('$id-value'), textAlign: TextAlign.center, style: AppType.title.copyWith(fontSize: 18, color: t.text, fontFeatures: AppType.tabular)),
        ),
        button('plus', Icons.add_rounded, onPlus),
      ]),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: context.tokens.raised, borderRadius: BorderRadius.circular(Radii.control)),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
      );
}

class _SwitchLine extends StatelessWidget {
  const _SwitchLine({super.key, required this.title, required this.subtitle, required this.on, required this.onTap});
  final String title, subtitle;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      scale: 0.99,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppType.body.copyWith(fontSize: 15, color: t.text)),
              Text(subtitle, style: AppType.caption.copyWith(fontSize: 13, color: t.textSecondary)),
            ]),
          ),
          const SizedBox(width: 10),
          IgnorePointer(child: Switch(value: on, onChanged: (_) {})),
        ]),
      ),
    );
  }
}

/// A replacement: tap the arrows to make it the main exercise (they trade places), the cross to drop it.
class _ReplacementRow extends StatelessWidget {
  const _ReplacementRow({required this.exercise, required this.onMain, required this.onRemove});
  final ExerciseInfo exercise;
  final VoidCallback onMain, onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(Radii.control)),
      child: Row(children: [
        ExerciseThumb(exercise: exercise, size: 40, radius: 10),
        const SizedBox(width: 12),
        Expanded(child: Text(exercise.name, style: AppType.title.copyWith(fontSize: 15, height: 1.2, color: t.text))),
        IconButton(key: ValueKey('main-${exercise.id}'), tooltip: 'Make it the main exercise', onPressed: onMain, icon: Icon(Icons.swap_vert_rounded, color: t.mint)),
        IconButton(key: ValueKey('drop-${exercise.id}'), tooltip: 'Remove replacement', onPressed: onRemove, icon: Icon(Icons.close_rounded, color: t.textSecondary)),
      ]),
    );
  }
}
