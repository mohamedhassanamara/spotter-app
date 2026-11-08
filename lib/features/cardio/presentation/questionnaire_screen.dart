import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/dates.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_plan_repository.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_snapshot.dart';
import '../domain/cardio_goal.dart';
import '../domain/feasibility.dart';
import '../domain/modality.dart';
import '../domain/questionnaire.dart';
import '../domain/starting_level.dart';
import '../domain/vo2_norms.dart';

/// First-run questionnaire (also Settings → Cardio plan). Six short steps, then a review that
/// shows the starting level, the feasibility check and the medical-clearance recommendation.
class QuestionnaireScreen extends ConsumerStatefulWidget {
  const QuestionnaireScreen({super.key});

  @override
  ConsumerState<QuestionnaireScreen> createState() => _QuestionnaireScreenState();
}

class _QuestionnaireScreenState extends ConsumerState<QuestionnaireScreen> {
  static const _titles = ['Your goal', 'Where you are now', 'Health check', 'Schedule', 'Equipment', 'Review'];
  var _step = 0;
  Questionnaire _q = const Questionnaire();
  var _loaded = false;
  var _distance = false;

  @override
  Widget build(BuildContext context) {
    final spec = ref.watch(cardioPlanSpecProvider);
    if (!_loaded && spec.hasValue) {
      _loaded = true;
      final existing = spec.value?.questionnaire;
      if (existing != null) {
        _q = existing;
        _distance = existing.isDistance;
        // The goal event is done: offer the next distance.
        final done = (ref.read(finishedCardioRecordsProvider).value ?? const []).any((r) => r.row.isGoalEvent);
        if (done && existing.raceGoal != null) {
          final next = RaceGoal.values[(existing.raceGoal!.index + 1).clamp(0, RaceGoal.values.length - 1)];
          _q = existing.copyWith(raceGoal: next, clearTargetDate: true, clearTargetTime: true);
        }
      }
    }
    final snap = ref.watch(cardioSnapshotProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_step])),
      body: SafeArea(
        child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: SStepIndicator(current: _step, total: _titles.length)),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              switch (_step) {
                0 => _goal(),
                1 => _ability(snap),
                2 => _screening(),
                3 => _schedule(),
                4 => _equipment(),
                _ => _review(snap),
              },
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(children: [
              if (_step > 0)
                SButton(key: const ValueKey('q-back'), expand: false, variant: SButtonVariant.secondary, onPressed: () => setState(() => _step--), label: 'Back'),
              const Spacer(),
              if (_step < _titles.length - 1)
                SButton(key: const ValueKey('q-next'), expand: false, onPressed: _canAdvance ? () => setState(() => _step++) : null, label: 'Next'),
            ]),
          ),
        ]),
      ),
    );
  }

  bool get _canAdvance {
    if (_step == 0) return _distance ? _q.raceGoal != null : _q.healthGoals.isNotEmpty;
    if (_step == 4) return _q.equipment.available.isNotEmpty && (!_q.isDistance || _q.equipment.canRun);
    return true;
  }

  Widget _chip<T>(String key, String label, bool selected, VoidCallback onTap) =>
      SChip(key: ValueKey(key), label: Text(label), selected: selected, onSelected: (_) => onTap());

  /// Longer single-choice lists are rows with a radio on the right, not a wall of pills.
  Widget _rows<T extends Enum>(String prefix, Iterable<(T, String)> options, T? current, void Function(T) pick) => Column(children: [
        for (final (v, label) in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SOptionRow(key: ValueKey('$prefix-${v.name}'), title: label, selected: current == v, onTap: () => pick(v)),
          ),
      ]);

  // ── 0 goal ───────────────────────────────────────────────────────────
  Widget _goal() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: _chip<bool>('q-goal-distance', 'Run a distance', _distance, () => setState(() {
          _distance = true;
          _q = _q.copyWith(healthGoals: const {});
        }))),
        const SizedBox(width: 8),
        Expanded(child: _chip<bool>('q-goal-health', 'Health & fitness', !_distance, () => setState(() {
          _distance = false;
          _q = _q.copyWith(clearRaceGoal: true, clearTargetDate: true, clearTargetTime: true);
        }))),
      ]),
      const SizedBox(height: 16),
      if (_distance) ...[
        const Text('Distance goals are running only (outdoors or on a treadmill).', style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        _rows<RaceGoal>('q-race', [for (final g in RaceGoal.values) (g, g.label)], _q.raceGoal, (g) => setState(() => _q = _q.copyWith(raceGoal: g))),
        const SizedBox(height: 16),
        ListTile(
          key: const ValueKey('q-target-date'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Target date (optional)'),
          subtitle: Text(_q.targetDate == null ? 'No date: the plan takes as long as your level needs' : DateFormat.yMMMd().format(_q.targetDate!)),
          trailing: _q.targetDate == null ? const Icon(Icons.event_outlined) : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _q = _q.copyWith(clearTargetDate: true))),
          onTap: () async {
            final now = ref.read(clockProvider)();
            final d = await showDatePicker(context: context, initialDate: _q.targetDate ?? now.add(const Duration(days: 84)), firstDate: now, lastDate: now.add(const Duration(days: 730)));
            if (d != null) setState(() => _q = _q.copyWith(targetDate: d));
          },
        ),
        TextField(
          key: const ValueKey('q-target-minutes'),
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Target time in minutes (optional)', helperText: 'Coaching is by heart-rate zone, not pace.'),
          controller: TextEditingController(text: _q.targetTime == null ? '' : '${_q.targetTime!.inMinutes}'),
          onChanged: (v) {
            final m = int.tryParse(v);
            _q = m == null || m <= 0 ? _q.copyWith(clearTargetTime: true) : _q.copyWith(targetTime: Duration(minutes: m));
          },
        ),
      ] else ...[
        const Text('Pick one or more. Health goals mix machines and running.', style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        for (final g in HealthGoal.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SOptionRow(
              key: ValueKey('q-health-${g.name}'),
              title: g.label,
              multi: true,
              selected: _q.healthGoals.contains(g),
              onTap: () => setState(() => _q = _q.copyWith(healthGoals: {..._q.healthGoals.where((x) => x != g), if (!_q.healthGoals.contains(g)) g})),
            ),
          ),
        for (final g in _q.healthGoals)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('${g.label}: ${g.blurb}', key: ValueKey('q-blurb-${g.name}'), style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ),
      ],
    ]);
  }

  // ── 1 ability ────────────────────────────────────────────────────────
  Widget _ability(CardioSnapshot? snap) {
    final needAge = snap == null || snap.age == null;
    final needSex = snap == null || snap.sex == null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeader('How long can you run continuously now?'),
      _rows<RunAbility>('q-run', [for (final r in RunAbility.values) (r, r.label)], _q.runAbility, (r) => setState(() => _q = _q.copyWith(runAbility: r))),
      const SectionHeader('Last time you did regular cardio'),
      _rows<CardioRecency>('q-recency', [for (final r in CardioRecency.values) (r, r.label)], _q.recency, (r) => setState(() => _q = _q.copyWith(recency: r))),
      const SectionHeader('Smoking'),
      _rows<Smoking>('q-smoking', [for (final r in Smoking.values) (r, r.label)], _q.smoking, (r) => setState(() => _q = _q.copyWith(smoking: r))),
      if (needAge || needSex) ...[
        const SectionHeader('About you'),
        const Text('Apple Health has no date of birth or biological sex for you. They set your max heart rate and VO2 max percentile.', style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        if (needAge)
          TextField(
            key: const ValueKey('q-age'),
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Age', suffixText: 'years'),
            controller: TextEditingController(text: _q.age?.toString() ?? ''),
            onChanged: (v) => _q = _q.copyWith(age: int.tryParse(v)?.clamp(10, 100)),
          ),
        if (needSex) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [for (final s in BiologicalSex.values) _chip<BiologicalSex>('q-sex-${s.name}', s.name == 'male' ? 'Male' : 'Female', _q.sex == s, () => setState(() => _q = _q.copyWith(sex: s)))]),
        ],
      ],
    ]);
  }

  // ── 2 screening ──────────────────────────────────────────────────────
  Widget _screening() {
    final s = _q.screening;
    Widget yn(String key, String text, bool v, ValueChanged<bool> on) => SwitchListTile(key: ValueKey(key), contentPadding: EdgeInsets.zero, title: Text(text), value: v, onChanged: (b) => setState(() => on(b)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('A quick health screening (PAR-Q style). It never blocks your plan; it only shapes it.', style: TextStyle(color: AppColors.textSecondary)),
      yn('q-chest', 'Do you ever feel chest pain during activity or at rest?', s.chestPain, (b) => _q = _q.copyWith(screening: Screening(chestPain: b, heartCondition: s.heartCondition, dizziness: s.dizziness, joints: s.joints))),
      yn('q-heart', 'Has a doctor told you that you have a heart condition?', s.heartCondition, (b) => _q = _q.copyWith(screening: Screening(chestPain: s.chestPain, heartCondition: b, dizziness: s.dizziness, joints: s.joints))),
      yn('q-dizzy', 'Do you feel dizzy or faint during exercise?', s.dizziness, (b) => _q = _q.copyWith(screening: Screening(chestPain: s.chestPain, heartCondition: s.heartCondition, dizziness: b, joints: s.joints))),
      const SectionHeader('Any joint problems?'),
      Wrap(spacing: 8, children: [
        for (final j in JointProblem.values)
          SChip(
            key: ValueKey('q-joint-${j.name}'),
            label: Text(j.label),
            selected: s.joints.contains(j),
            onSelected: (on) => setState(() => _q = _q.copyWith(screening: Screening(chestPain: s.chestPain, heartCondition: s.heartCondition, dizziness: s.dizziness, joints: {...s.joints.where((x) => x != j), if (on) j}))),
          ),
      ]),
      if (s.hasJointProblems) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Your plan will favour low-impact machines.', style: TextStyle(color: AppColors.textSecondary))),
      if (s.needsClearance) _clearanceBanner(),
    ]);
  }

  Widget _clearanceBanner() => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: GameCard(
          key: const ValueKey('q-clearance'),
          accent: AppColors.warning,
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.health_and_safety_outlined, color: AppColors.warning),
            SizedBox(width: 12),
            Expanded(child: Text('You answered yes to a heart or dizziness question. We recommend getting medical clearance before you start. You can still continue: it is your call.')),
          ]),
        ),
      );

  // ── 3 schedule ───────────────────────────────────────────────────────
  Widget _schedule() {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(child: Text('Sessions per week', style: TextStyle(fontWeight: FontWeight.w700))),
        IconButton(key: const ValueKey('q-sessions-minus'), icon: const Icon(Icons.remove_circle_outline), onPressed: _q.sessionsPerWeek > 2 ? () => setState(() => _q = _q.copyWith(sessionsPerWeek: _q.sessionsPerWeek - 1)) : null),
        Text('${_q.sessionsPerWeek}', key: const ValueKey('q-sessions-value'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        IconButton(key: const ValueKey('q-sessions-plus'), icon: const Icon(Icons.add_circle_outline), onPressed: _q.sessionsPerWeek < 6 ? () => setState(() => _q = _q.copyWith(sessionsPerWeek: _q.sessionsPerWeek + 1)) : null),
      ]),
      const Text('Two to six. Three is a good start.', style: TextStyle(color: AppColors.textSecondary)),
      const SectionHeader('Preferred days (optional)'),
      Wrap(spacing: 8, children: [
        for (var d = 1; d <= 7; d++)
          SChip(
            key: ValueKey('q-day-$d'),
            label: Text(names[d - 1]),
            selected: _q.preferredWeekdays.contains(d),
            onSelected: (on) => setState(() => _q = _q.copyWith(preferredWeekdays: {..._q.preferredWeekdays.where((x) => x != d), if (on) d})),
          ),
      ]),
      const SizedBox(height: 8),
      const Text('Days you lift legs are kept free of cardio automatically.', style: TextStyle(color: AppColors.textSecondary)),
    ]);
  }

  // ── 4 equipment ──────────────────────────────────────────────────────
  Widget _equipment() {
    final e = _q.equipment;
    Widget tile(CardioModality m, String sub) => SwitchListTile(
          key: ValueKey('q-eq-${m.name}'),
          contentPadding: EdgeInsets.zero,
          title: Text(m.label),
          subtitle: Text(sub),
          value: e.has(m),
          onChanged: (on) => setState(() => _q = _q.copyWith(
                equipment: Equipment(
                  outdoor: m == CardioModality.outdoorRun ? on : e.outdoor,
                  treadmill: m == CardioModality.treadmill ? on : e.treadmill,
                  bike: m == CardioModality.bike ? on : e.bike,
                  stairMachine: m == CardioModality.stairMachine ? on : e.stairMachine,
                  elliptical: m == CardioModality.elliptical ? on : e.elliptical,
                ),
              )),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      tile(CardioModality.outdoorRun, 'Can you run outside?'),
      tile(CardioModality.treadmill, 'Speed and incline'),
      tile(CardioModality.bike, 'Levels or watts'),
      tile(CardioModality.stairMachine, 'Levels'),
      tile(CardioModality.elliptical, 'Levels'),
      if (_q.isDistance && !e.canRun)
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('A distance goal needs outdoor running or a treadmill.', key: ValueKey('q-eq-warning'), style: TextStyle(color: AppColors.danger))),
      const SizedBox(height: 8),
      const Text('Each machine\'s levels are learned from your sessions: you never have to configure them.', style: TextStyle(color: AppColors.textSecondary)),
    ]);
  }

  // ── 5 review ─────────────────────────────────────────────────────────
  Widget _review(CardioSnapshot? snap) {
    if (snap == null) return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
    final level = levelFromSnapshot(_q, snap);
    final now = dateOnly(ref.read(clockProvider)());
    final fz = _q.raceGoal == null
        ? null
        : checkFeasibility(goal: _q.raceGoal!, level: level.level, runAbility: _q.runAbility, sessionsPerWeek: _q.sessionsPerWeek, start: now, targetDate: _q.targetDate);
    final issues = _q.validate();
    final hasPlan = ref.watch(cardioPlanSpecProvider).value != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      GameCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Starting level ${level.level} of 10', key: const ValueKey('q-level'), style: AppType.titleL),
          const SizedBox(height: 4),
          Text('${level.points} of ${level.maxPoints} points${level.level == level.cap && level.cap < 10 ? ' · capped by what you can run today' : ''}', style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          for (final p in level.parts) Padding(padding: const EdgeInsets.only(top: 2), child: Text('${p.name}: ${p.points}/${p.max} · ${p.detail}', style: const TextStyle(fontSize: 13))),
        ]),
      ),
      if (_q.screening.needsClearance) _clearanceBanner(),
      if (fz != null) ...[
        const SizedBox(height: 12),
        GameCard(
          key: const ValueKey('q-feasibility'),
          accent: fz.feasible ? AppColors.primary : AppColors.warning,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fz.feasible ? 'Your date works' : 'That date is too soon', style: AppType.titleL),
            const SizedBox(height: 6),
            Text(fz.message),
            if (!fz.feasible) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton(key: const ValueKey('q-use-proposed'), onPressed: () => setState(() => _q = _q.copyWith(targetDate: fz.proposedDate)), child: Text('Use ${DateFormat.yMMMd().format(fz.proposedDate!)}')),
                if (fz.intermediateGoal != null)
                  OutlinedButton(key: const ValueKey('q-use-intermediate'), onPressed: () => setState(() => _q = _q.copyWith(raceGoal: fz.intermediateGoal)), child: Text('Go for the ${fz.intermediateGoal!.label} first')),
                OutlinedButton(key: const ValueKey('q-keep-date'), onPressed: () => _create(level), child: const Text('Keep my date anyway')),
              ]),
            ],
          ]),
        ),
      ],
      const SizedBox(height: 16),
      for (final i in issues) Text(i, style: const TextStyle(color: AppColors.danger)),
      FilledButton(
        key: const ValueKey('q-create'),
        onPressed: issues.isEmpty && (fz == null || fz.feasible) ? () => _create(level) : null,
        child: Text(hasPlan ? 'Regenerate my plan' : 'Create my plan'),
      ),
    ]);
  }

  Future<void> _create(StartingLevel level) async {
    final hasPlan = ref.read(cardioPlanSpecProvider).value != null;
    if (hasPlan) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Regenerate your plan?'),
          content: const Text('This replaces your current cardio plan and starts a new one from today.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(key: const ValueKey('q-confirm-regenerate'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Regenerate')),
          ],
        ),
      );
      if (ok != true) return;
    }
    final start = dateOnly(ref.read(clockProvider)());
    await ref.read(cardioPlanControllerProvider).save(CardioPlanSpec(questionnaire: _q, level: level.level, start: start));
    if (!mounted) return;
    context.go(Routes.cardio);
  }
}

