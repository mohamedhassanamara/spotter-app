import '../../../core/domain/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/routine_planner.dart';
import '../data/backfill_service.dart';
import '../data/finish_service.dart';
import '../domain/backfill_draft.dart';

/// Log a workout afterwards: pick the day (and optionally the time and length), a routine or an empty workout, then a fast grid of sets
/// prefilled with the suggestions (✓ accepts a set as it is, or change the numbers first). Saved workouts count fully.
class LogPastWorkoutScreen extends ConsumerStatefulWidget {
  const LogPastWorkoutScreen({super.key, required this.date});
  final DateTime date;

  @override
  ConsumerState<LogPastWorkoutScreen> createState() => _LogPastWorkoutScreenState();
}

class _LogPastWorkoutScreenState extends ConsumerState<LogPastWorkoutScreen> {
  late DateTime _date = dateOnly(widget.date);
  late TimeOfDay _time;
  var _duration = 60;
  int? _routineId;
  String? _routineName;
  BackfillDraft? _draft;
  int? _replace;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider)();
    _time = dateOnly(widget.date) == dateOnly(now) ? TimeOfDay(hour: now.hour, minute: 0) : const TimeOfDay(hour: 18, minute: 0);
  }

  DateTime get _start => DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);

  Future<void> _continue() async {
    final svc = ref.read(backfillProvider);
    final existing = await svc.workoutsOn(_date);
    int? replace;
    if (existing.isNotEmpty && mounted) {
      final choice = await showAppDialog<String>(
        context: context,
        builder: (ctx) => AppDialog(
          stacked: true,
          title: 'This day already has a workout',
          message: '${existing.map((s) => s.name).join(', ')} is on ${DateFormat('EEE d MMM').format(_date)}. Add another one, or edit the existing one?',
          actions: [
            SButton(key: const ValueKey('past-add-another'), label: 'Add another', onPressed: () => Navigator.pop(ctx, 'add')),
            SButton(key: const ValueKey('past-edit-existing'), label: 'Edit the existing one', variant: SButtonVariant.secondary, background: ctx.tokens.track, onPressed: () => Navigator.pop(ctx, 'edit')),
            SButton(key: const ValueKey('past-cancel'), label: 'Cancel', variant: SButtonVariant.text, onPressed: () => Navigator.pop(ctx)),
          ],
        ),
      );
      if (choice == null) return;
      if (choice == 'edit') replace = existing.last.id;
    }
    setState(() => _busy = true);
    final draft = replace != null
        ? await svc.draftFromSession(replace)
        : await svc.draftFor(start: _start, durationMin: _duration, routineId: _routineId, routineName: _routineName);
    if (!mounted) return;
    setState(() {
      _draft = draft;
      _replace = replace;
      _busy = false;
    });
  }

  Future<void> _save() async {
    final d = _draft!;
    setState(() => _busy = true);
    try {
      final summary = await ref.read(backfillProvider).save(d, replace: _replace);
      if (!mounted) return;
      final today = dateOnly(ref.read(clockProvider)());
      if (dateOnly(d.start) == today) {
        // Today: the usual after-workout sequence.
        ref.read(lastSummaryProvider.notifier).set(summary);
        context.pushReplacement(Routes.summary);
      } else {
        await _confirmation(summary, d);
        if (mounted) context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: $e')));
      }
    }
  }

  Future<void> _confirmation(SessionSummary s, BackfillDraft d) => showAppDialog<void>(
        context: context,
        builder: (ctx) => AppDialog(
          title: 'Saved for ${DateFormat('EEE d MMM').format(d.start)}',
          message: [
            '${s.workingSets} working sets · +${s.xpSession + s.xpBonus} XP',
            if (s.rankGains.isNotEmpty) 'Ranks up: ${s.rankGains.take(3).map((r) => '${r.name} to ${r.to}').join(', ')}' else 'No rank changes',
            if (s.streakAfter != s.streakBefore) 'Streak: ${s.streakBefore} to ${s.streakAfter} days' else 'Streak: ${s.streakAfter} days',
          ].join('\n'),
          actions: [SButton(key: const ValueKey('past-saved-ok'), label: 'Done', compact: true, onPressed: () => Navigator.pop(ctx))],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return Scaffold(
      appBar: AppBar(
        title: Text(draft == null ? 'Log a past workout' : 'Log · ${DateFormat('EEE d MMM').format(draft.start)}'),
        leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => context.pop()),
      ),
      body: SafeArea(child: Swap(id: draft == null, fill: true, child: draft == null ? _setup(context) : _Grid(draft: draft, replacing: _replace != null, busy: _busy, onSave: _save, onChanged: () => setState(() {})))),
    );
  }

  Widget _setup(BuildContext context) {
    final routines = ref.watch(routinesProvider).value ?? const [];
    final today = dateOnly(ref.watch(clockProvider)());
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const SectionHeader('When'),
          Material(
            type: MaterialType.transparency,
            child: Column(children: [
              ListTile(
                key: const ValueKey('past-date'),
                leading: const Icon(Icons.event_rounded),
                title: const Text('Date'),
                trailing: RollingText(DateFormat('EEE d MMM yyyy').format(_date), align: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                onTap: () async {
                  final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(today.year - 5), lastDate: today);
                  if (d != null) setState(() => _date = dateOnly(d));
                },
              ),
              ListTile(
                key: const ValueKey('past-time'),
                leading: const Icon(Icons.schedule_rounded),
                title: const Text('Start time (optional)'),
                trailing: RollingText(_time.format(context), align: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: _time);
                  if (t != null) setState(() => _time = t);
                },
              ),
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: const Text('Duration'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(key: const ValueKey('past-dur-minus'), icon: const Icon(Icons.remove_circle_outline), onPressed: () => setState(() => _duration = (_duration - 5).clamp(5, 600))),
                  RollingText('$_duration min', textKey: const ValueKey('past-dur'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  IconButton(key: const ValueKey('past-dur-plus'), icon: const Icon(Icons.add_circle_outline), onPressed: () => setState(() => _duration = (_duration + 5).clamp(5, 600))),
                ]),
              ),
            ]),
          ),
          const SectionHeader('What you did'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            SChip(key: const ValueKey('past-routine-empty'), label: const Text('Empty workout'), selected: _routineId == null, onSelected: (_) => setState(() { _routineId = null; _routineName = null; })),
            for (final r in routines)
              SChip(key: ValueKey('past-routine-${r.routine.id}'), label: Text(r.routine.name), selected: _routineId == r.routine.id, onSelected: (_) => setState(() { _routineId = r.routine.id; _routineName = r.routine.name; })),
          ]),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: SButton(key: const ValueKey('past-continue'), label: 'Continue', expand: true, busy: _busy, onPressed: _busy ? null : _continue),
      ),
    ]);
  }
}

class _Grid extends ConsumerStatefulWidget {
  const _Grid({required this.draft, required this.replacing, required this.busy, required this.onSave, required this.onChanged});
  final BackfillDraft draft;
  final bool replacing;
  final bool busy;
  final VoidCallback onSave;
  final VoidCallback onChanged;

  @override
  ConsumerState<_Grid> createState() => _GridState();
}

class _GridState extends ConsumerState<_Grid> {
  BackfillDraft get d => widget.draft;

  Future<void> _addExercise({int? replaceAt}) async {
    final id = await context.push<String>(Routes.pickExercise);
    if (id == null) return;
    final info = (await ref.read(catalogProvider.future))[id];
    if (info == null) return;
    final plan = DraftExercise.fromPlan(await ref.read(routinePlannerProvider).planAdhoc(info));
    setState(() {
      if (replaceAt == null) {
        d.exercises.add(plan);
      } else {
        d.exercises[replaceAt] = plan;
      }
    });
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), children: [
          if (widget.replacing) Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Editing the existing workout: saving replaces it.', style: TextStyle(color: AppColors.warning, fontSize: 13))),
          SmoothColumn(children: [for (var i = 0; i < d.exercises.length; i++) KeyedSubtree(key: ObjectKey(d.exercises[i]), child: _ExerciseCard(
            key: ValueKey('past-ex-$i-${d.exercises[i].exerciseId}'),
            index: i,
            exercise: d.exercises[i],
            onChanged: () { setState(() {}); widget.onChanged(); },
            onRemove: () { setState(() => d.exercises.removeAt(i)); widget.onChanged(); },
            onReplace: () => _addExercise(replaceAt: i),
          ))]),
          OutlinedButton.icon(key: const ValueKey('past-add-exercise'), onPressed: _addExercise, icon: const Icon(Icons.add_rounded), label: const Text('Add exercise')),
          Reveal(child: d.exercises.isNotEmpty ? null : Padding(padding: EdgeInsets.only(top: 12), child: Text('Add the exercises you did.', style: TextStyle(color: AppColors.textSecondary)))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Row(children: [
          Expanded(child: SButton(key: const ValueKey('past-accept-all'), label: 'Accept all', variant: SButtonVariant.secondary, onPressed: d.exercises.isEmpty ? null : () { setState(d.acceptAll); widget.onChanged(); })),
          const SizedBox(width: 8),
          Expanded(child: SButton(key: const ValueKey('past-save'), label: 'Save · ${d.doneWorkingSets} sets', busy: widget.busy, onPressed: d.doneWorkingSets == 0 || widget.busy ? null : widget.onSave)),
        ]),
      ),
    ]);
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({super.key, required this.index, required this.exercise, required this.onChanged, required this.onRemove, required this.onReplace});
  final int index;
  final DraftExercise exercise;
  final VoidCallback onChanged, onRemove, onReplace;

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    var n = 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            PopupMenuButton<String>(
              key: ValueKey('past-ex-menu-$index'),
              onSelected: (v) => v == 'remove' ? onRemove() : onReplace(),
              itemBuilder: (_) => const [PopupMenuItem(value: 'replace', child: Text('Replace exercise')), PopupMenuItem(value: 'remove', child: Text('Remove exercise'))],
            ),
          ]),
          SmoothColumn(children: [for (var i = 0; i < e.sets.length; i++)
            _SetRow(
              key: ObjectKey(e.sets[i]),
              exerciseIndex: index,
              setIndex: i,
              label: e.sets[i].warmup ? 'W' : e.sets[i].drop ? 'D' : '${++n}',
              set: e.sets[i],
              onChanged: onChanged,
              onDelete: () {
                e.sets.removeAt(i);
                onChanged();
              },
            )]),
          TextButton.icon(key: ValueKey('past-add-set-$index'), onPressed: () { e.addSet(); onChanged(); }, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add set')),
        ]),
      ),
    );
  }
}

class _SetRow extends StatefulWidget {
  const _SetRow({super.key, required this.exerciseIndex, required this.setIndex, required this.label, required this.set, required this.onChanged, required this.onDelete});
  final int exerciseIndex, setIndex;
  final String label;
  final DraftSet set;
  final VoidCallback onChanged, onDelete;

  @override
  State<_SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<_SetRow> {
  late final _w = TextEditingController(text: _kg(widget.set.weight));
  late final _r = TextEditingController(text: '${widget.set.reps}');

  static String _kg(double w) => w == w.roundToDouble() ? '${w.round()}' : w.toString();

  @override
  void dispose() {
    _w.dispose();
    _r.dispose();
    super.dispose();
  }

  static String _effort(int? e) => e == null ? '–' : e == 0 ? 'F' : e == 3 ? '3+' : '$e';

  @override
  Widget build(BuildContext context) {
    final s = widget.set;
    final key = '${widget.exerciseIndex}-${widget.setIndex}';
    final field = InputDecoration(isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8), filled: true, fillColor: context.tokens.raised, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(width: 22, child: Text(widget.label, style: TextStyle(fontWeight: FontWeight.w800, color: s.warmup ? AppColors.textSecondary : AppColors.accent))),
        SizedBox(
          width: 74,
          child: TextField(
            key: ValueKey('past-w-$key'),
            controller: _w,
            decoration: field.copyWith(suffixText: unitLabel),
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]'))],
            onChanged: (v) {
              final typed = double.tryParse(v.replaceAll(',', '.'));
              if (typed != null) s.weight = Units.stored(typed);
              widget.onChanged();
            },
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 58,
          child: TextField(
            key: ValueKey('past-r-$key'),
            controller: _r,
            decoration: field,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (v) {
              s.reps = int.tryParse(v) ?? s.reps;
              widget.onChanged();
            },
          ),
        ),
        const SizedBox(width: 6),
        if (!s.warmup)
          InkWell(
            key: ValueKey('past-effort-$key'),
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              s.effort = s.effort == null ? 0 : (s.effort! + 1) > 3 ? null : s.effort! + 1;
              setState(() {});
              widget.onChanged();
            },
            child: Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: context.tokens.raised, shape: BoxShape.circle), child: RollingText(_effort(s.effort), align: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
          )
        else
          const SizedBox(width: 36),
        const Spacer(),
        IconButton(
          key: ValueKey('past-done-$key'),
          tooltip: s.done ? 'Done' : 'Accept this set',
          icon: Swap(id: s.done, sized: false, alignment: Alignment.center, duration: Motion.fast, child: Icon(s.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: s.done ? AppColors.primary : AppColors.textSecondary)),
          onPressed: () {
            s.done = !s.done;
            setState(() {});
            widget.onChanged();
          },
        ),
        IconButton(visualDensity: VisualDensity.compact, tooltip: 'Remove set', icon: const Icon(Icons.close_rounded, size: 18), onPressed: widget.onDelete),
      ]),
    );
  }
}
