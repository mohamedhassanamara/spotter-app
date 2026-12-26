import '../../../core/domain/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../app_providers.dart';
import '../../../core/domain/history.dart';
import '../../../core/domain/training.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../coach/domain/guardrail.dart';
import '../../coach/domain/suggestion_engine.dart';
import '../../library/presentation/exercise_thumb.dart';

/// One finished session, reloaded whenever history changes.
final sessionDetailProvider = FutureProvider.family<HistSession?, int>((ref, id) async {
  ref.watch(historyProvider);
  final catalog = await ref.watch(catalogProvider.future);
  return ref.watch(historyRepositoryProvider).loadSession(id, catalog);
});

/// Sets of a session whose saved numbers equal the suggestion, for sessions logged before the keypad-save
/// fix (empty for newer ones and for imports).
final suspectSetsProvider = FutureProvider.family<Set<int>, int>((ref, id) async {
  final s = await ref.watch(sessionDetailProvider(id).future);
  if (s == null || s.imported) return const {};
  final repo = ref.watch(historyRepositoryProvider);
  final fixedAt = await repo.savedValuesFixedAt();
  if (fixedAt == null || !s.startedAt.isBefore(fixedAt)) return const {};
  return repo.suspectSetIds(id);
});

String suggestionKindLabel(SuggestionKind k) => switch (k) {
      SuggestionKind.calibration => 'First time',
      SuggestionKind.seeded => 'From your first time',
      SuggestionKind.increase => 'More weight',
      SuggestionKind.addReps => 'Same weight, more reps',
      SuggestionKind.reduce => 'A little lighter',
      SuggestionKind.plateauDeload => 'Lighter, to get unstuck',
      SuggestionKind.egoFreeze => 'Lighter, after too heavy',
      SuggestionKind.none => '',
    };

class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final int sessionId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await confirm(
      context,
      title: 'Delete this workout?',
      message: 'Its sets and its XP go with it. Achievements stay. This cannot be undone.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(historyRepositoryProvider).deleteSession(sessionId);
    if (context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionDetailProvider(sessionId));
    final suspects = ref.watch(suspectSetsProvider(sessionId)).value ?? const <int>{};
    return Scaffold(
      appBar: AppBar(
        title: const Text(''),
        actions: [
          IconButton(
            tooltip: 'Delete workout',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(context, ref),
          ),
        ],
      ),
      body: AsyncBody<HistSession?>(
        value: session,
        builder: (s) {
          if (s == null) {
            return const EmptyState(icon: Icons.event_busy_rounded, title: 'This workout is gone', message: 'It may have been deleted.');
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
            children: [
              Text(s.name, style: AppType.displayL),
              const SizedBox(height: 4),
              Text(
                DateFormat('EEEE d MMMM y, HH:mm').format(s.startedAt),
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 28, runSpacing: 14, children: [
                _Number(formatDuration(s.duration), 'time'),
                _Number('${s.workingSets.length}', 'sets'),
                _Number(formatVolume(s.volume), 'lifted'),
                if (s.xpEarned > 0) _Number('+${s.xpEarned}', 'XP'),
                if (s.readinessScore != null) _Number('${s.readinessScore}', 'readiness'),
              ]),
              Reveal(child: suspects.isEmpty ? null : Padding(
                padding: const EdgeInsets.only(top: 12),
                child: AppCard(
                  key: const ValueKey('suspect-sets-card'),
                  borderColor: AppColors.warning,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.fact_check_outlined, color: AppColors.warning),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${suspects.length} set${suspects.length == 1 ? '' : 's'} here may show the suggestion instead of what you typed, because of an old mistake in the app. Tap a set to correct it.',
                        style: const TextStyle(height: 1.35),
                      ),
                    ),
                  ]),
                ),
              )),
              if (s.notes.trim().isNotEmpty) ...[
                const SectionHeader('Notes'),
                Text(s.notes, style: const TextStyle(fontSize: 15, height: 1.4)),
              ],
              const SizedBox(height: 12),
              if (s.exercises.isEmpty)
                Text('No sets were logged.', style: TextStyle(color: AppColors.textSecondary)),
              for (final e in s.exercises) ...[
                _ExerciseBlock(exercise: e, suspects: suspects),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// One figure of the workout and what it is.
class _Number extends StatelessWidget {
  const _Number(this.value, this.label);
  final String value, label;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(value, style: AppType.number.copyWith(fontSize: 30, color: context.tokens.text)),
        Text(label, style: AppType.bodyS.copyWith(color: context.tokens.textSecondary)),
      ]);
}

class _ExerciseBlock extends ConsumerWidget {
  const _ExerciseBlock({required this.exercise, this.suspects = const {}});
  final HistExercise exercise;
  final Set<int> suspects;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = exercise;
    final info = ref.watch(catalogProvider).value?[e.exerciseId];
    var workingIndex = 0;
    final plan = [
      if (suggestionKindLabel(e.suggestionKind).isNotEmpty) suggestionKindLabel(e.suggestionKind),
      if (e.suggestedWeight != null) 'planned ${formatKg(e.suggestedWeight!)} $unitLabel × ${e.range}',
    ].join(', ');
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: context.tokens.hairline, width: 0.5))),
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => context.push(Routes.exerciseHistory(e.exerciseId)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              if (info != null) ...[ExerciseThumb(exercise: info, size: 40, radius: 10), const SizedBox(width: 12)],
              Expanded(child: Text(e.name, style: AppType.titleL.copyWith(fontSize: 24))),
              Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
            ]),
          ),
        ),
        if (plan.isNotEmpty) Text(plan, style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 10),
        for (final hs in e.sets)
          _SetRow(set: hs, index: hs.set.isWarmup ? null : ++workingIndex, suspect: suspects.contains(hs.id)),
        if (e.notes.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(e.notes, style: TextStyle(fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
          ),
      ]),
    );
  }
}

class _SetRow extends ConsumerWidget {
  const _SetRow({required this.set, required this.index, this.suspect = false});
  final HistSet set;
  final int? index;

  /// The saved numbers are exactly the suggestion (see [suspectSetsProvider]).
  final bool suspect;

  Future<void> _correct(BuildContext context, WidgetRef ref) async {
    final result = await showAppDialog<(double, int)>(
      context: context,
      builder: (_) => _CorrectSetDialog(weight: set.set.weight, reps: set.set.reps),
    );
    if (result == null) return;
    await ref.read(historyRepositoryProvider).correctSet(set.id, weight: result.$1, reps: result.$2);
    ref.invalidate(historyProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = set.set;
    final reason = OverrideReason.fromName(set.overrideReason);
    return InkWell(
      key: ValueKey('hist-set-${set.id}'),
      onTap: s.completed ? () => _correct(context, ref) : null,
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 24, child: Text(s.isWarmup ? 'W' : '$index', style: AppType.number.copyWith(fontSize: 20, color: AppColors.textTertiary))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Swap(id: (s.weight, s.reps), child: Text(
              '${formatKg(s.weight)} $unitLabel × ${s.reps}${s.partials ? ' and partials' : ''}',
              style: AppType.number.copyWith(fontSize: 22, color: s.isWarmup ? AppColors.textSecondary : AppColors.textPrimary),
            )),
            Reveal(child: !suspect ? null :
              Padding(
                padding: EdgeInsets.only(top: 2),
                child: Text('Same as the suggestion. Tap to correct.', style: TextStyle(color: AppColors.warning, fontSize: 13, fontWeight: FontWeight.w600)),
              )),
            if (s.isGoodOverride)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(children: [
                  Icon(Icons.trending_up_rounded, size: 16, color: AppColors.green),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text('Heavier than planned, and you made the reps',
                        key: ValueKey('good-override-${set.id}'), style: TextStyle(color: AppColors.green, fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ]),
              )
            else if (s.isOverride)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(children: [
                  Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.warning),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      '${s.isEgoSet ? 'Too heavy to count for your rank' : 'Not the planned weight'}${reason == null ? '' : ' (${reason.label.toLowerCase()})'}',
                      style: TextStyle(color: s.isEgoSet ? AppColors.danger : AppColors.warning, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
        if (!s.isWarmup)
          Text(
            [if (s.rpe != null) 'effort ${formatRpe(s.rpe!)}', '${formatKg(s.e1rm().roundToDouble())} $unitLabel max'].join(', '),
            style: AppType.bodyS.copyWith(color: AppColors.textTertiary),
          ),
      ]),
    ));
  }
}

/// KG and REPS of a saved set. Owns its controllers so they outlive the closing animation.
class _CorrectSetDialog extends StatefulWidget {
  const _CorrectSetDialog({required this.weight, required this.reps});
  final double weight;
  final int reps;

  @override
  State<_CorrectSetDialog> createState() => _CorrectSetDialogState();
}

class _CorrectSetDialogState extends State<_CorrectSetDialog> {
  late final _kg = TextEditingController(text: formatKg(widget.weight));
  late final _reps = TextEditingController(text: '${widget.reps}');

  @override
  void dispose() {
    _kg.dispose();
    _reps.dispose();
    super.dispose();
  }

  void _save() {
    final w = double.tryParse(_kg.text.replaceAll(',', '.')), r = int.tryParse(_reps.text);
    if (w == null || r == null || r < 0) return;
    Navigator.of(context).pop((_kg.text == formatKg(widget.weight) ? widget.weight : Units.stored(w), r));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Correct this set'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            key: const ValueKey('correct-kg'),
            controller: _kg,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration: InputDecoration(labelText: 'Weight ($unitLabel)'),
          ),
          TextField(
            key: const ValueKey('correct-reps'),
            controller: _reps,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Reps'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(key: const ValueKey('correct-save'), onPressed: _save, child: const Text('Save')),
        ],
      );
}
