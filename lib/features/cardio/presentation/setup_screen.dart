import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/platform/platform_words.dart';
import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../data/cardio_plan.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_snapshot.dart';
import '../data/health_access.dart';
import '../data/imported_providers.dart';
import '../domain/cardio_goal.dart';
import '../domain/feasibility.dart';
import '../domain/modality.dart';
import '../domain/plan_generator.dart';
import '../domain/plan_models.dart';
import '../domain/questionnaire.dart';
import '../domain/session_text.dart';
import '../domain/starting_level.dart';
import '../domain/vo2_norms.dart';
import 'run_widgets.dart';

enum _Page {
  kind, goal,
  date,
  ability,
  recency,
  about,
  days,
  machines,
  start,
  review;

  static _Page? named(String? n) => n == null ? null : values.where((p) => p.name == n).firstOrNull;
}

/// Makes the cardio plan: one question a page, a tap answers it, and the last page shows the plan before anything is kept.
class CardioSetupScreen extends ConsumerStatefulWidget {
  const CardioSetupScreen({super.key, this.only});

  /// Changes one thing of the running plan (`days` or `machines`), which goes on where it is. Null: a new plan.
  final String? only;

  @override
  ConsumerState<CardioSetupScreen> createState() => _CardioSetupScreenState();
}

class _CardioSetupScreenState extends ConsumerState<CardioSetupScreen> {
  late var _page = _only ?? _Page.kind;
  _Page? get _only => _Page.named(widget.only);
  Questionnaire _q = const Questionnaire(preferredWeekdays: {1, 3, 5});
  bool? _distance;
  RunAbility? _ability;
  CardioRecency? _recency;

  /// The day the plan begins: always asked, never assumed.
  DateTime? _start;
  bool _loaded = false, _saving = false;
  final _age = TextEditingController();

  @override
  void initState() {
    super.initState();
    // The level is worked out from what Health knows, so it is asked for now.
    Future.microtask(() async {
      await ref.read(cardioHealthAccessProvider).ensure();
    });
  }

  @override
  void dispose() {
    _age.dispose();
    super.dispose();
  }

  List<_Page> get _pages => _only != null ? [_only!] : [for (final p in _Page.values) if (p != _Page.date || _distance == true) p];

  void _go(int by) => setState(() => _page = _pages[(_pages.indexOf(_page) + by).clamp(0, _pages.length - 1)]);

  /// A tapped answer shows for a moment, then the next question comes.
  Future<void> _answer(VoidCallback set) async {
    setState(set);
    final from = _page;
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (mounted && _page == from) _go(1);
  }

  void _load(CardioPlanSpec spec) {
    _q = spec.questionnaire.copyWith(clearTargetDate: spec.questionnaire.targetDate?.isBefore(ref.read(todayProvider)) ?? false);
    _distance = _q.isDistance;
    _ability = _q.runAbility;
    _recency = _q.recency;
    _age.text = _q.age?.toString() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final spec = ref.watch(cardioPlanSpecProvider);
    if (!_loaded && spec.hasValue) {
      _loaded = true;
      if (spec.value case final s?) _load(s);
    }
    final pages = _pages, at = pages.indexOf(_page);
    return PopScope(
      canPop: at == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _go(-1);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_only != null ? 'Change your plan' : spec.value == null ? 'Your cardio plan' : 'A new plan')),
        body: SafeArea(
          child: Column(children: [
            if (_only == null) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: SStepIndicator(current: at, total: pages.length)),
            Expanded(
              child: Swap(
                id: _page,
                fill: true,
                child: ListView(key: PageStorageKey(_page), padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: _content()),
              ),
            ),
            if (_next case final next?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SButton(key: const ValueKey('setup-next'), label: next.$1, busy: _saving, onPressed: next.$2),
              ),
          ]),
        ),
      ),
    );
  }

  /// The button of the page; none where the answer itself moves on.
  (String, VoidCallback?)? get _next => _only != null ? ('Save', _q.preferredWeekdays.length < 2 || _q.validate().isNotEmpty ? null : _adjust) : switch (_page) {
        _Page.kind || _Page.ability || _Page.recency => null,
        _Page.start => _start == null ? null : ('Show my plan', () => _go(1)),
        _Page.goal => _distance! ? null : ('Continue', _q.healthGoals.isEmpty ? null : () => _go(1)),
        _Page.date => (_q.targetDate == null ? 'No date, take the time I need' : 'Continue', () => _go(1)),
        _Page.about => ('Continue', () => _go(1)),
        _Page.days => ('Continue', _q.preferredWeekdays.length < 2 ? null : () => _go(1)),
        _Page.machines => ('Continue', _q.validate().isEmpty ? () => _go(1) : null),
        _Page.review => (ref.read(cardioPlanSpecProvider).value == null ? 'Start this plan' : 'Replace my plan', _create),
      };

  Widget _title(String title, [String? sub]) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppType.titleL),
          if (sub != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(sub, style: AppType.body.copyWith(color: AppColors.textSecondary))),
        ]),
      );

  Widget _option(String key, String title, bool selected, VoidCallback onTap, {String? sub, bool multi = false}) =>
      Padding(padding: const EdgeInsets.only(bottom: 10), child: SOptionRow(key: ValueKey(key), title: title, subtitle: sub, selected: selected, multi: multi, onTap: onTap));

  List<Widget> _content() {
    final snap = ref.watch(cardioSnapshotProvider).value;
    switch (_page) {
      case _Page.kind:
        return [
          _title('What do you want from cardio?', 'Spotter builds a plan around it and changes it every week to fit how it went.'),
          _option('setup-health', 'Get fitter and healthier', _distance == false, () => _answer(() {
                _distance = false;
                _q = _q.copyWith(clearRaceGoal: true, clearTargetDate: true, clearTargetTime: true);
              }), sub: 'Any machine, or outside'),
          _option('setup-distance', 'Run a distance', _distance == true, () => _answer(() {
                _distance = true;
                _q = _q.copyWith(healthGoals: const {});
              }), sub: '3K to a marathon, from zero if needed'),
        ];
      case _Page.goal:
        return _distance!
            ? [
                _title('How far?'),
                for (final g in RaceGoal.values) _option('setup-race-${g.name}', g.label, _q.raceGoal == g, () => _answer(() => _q = _q.copyWith(raceGoal: g))),
              ]
            : [
                _title('What matters most?', 'Pick one or more.'),
                for (final g in HealthGoal.values)
                  _option('setup-goal-${g.name}', g.label, _q.healthGoals.contains(g), () => setState(() => _q = _q.copyWith(healthGoals: _q.healthGoals.contains(g) ? ({..._q.healthGoals}..remove(g)) : {..._q.healthGoals, g})), sub: g.blurb, multi: true),
              ];
      case _Page.date:
        final d = _q.targetDate;
        return [
          _title('Is there a date?', 'A race, a holiday. Without one the plan takes as long as you need.'),
          SCard(
            key: const ValueKey('setup-date'),
            onTap: () async {
              final now = ref.read(todayProvider);
              final picked = await showDatePicker(context: context, initialDate: d ?? addDays(now, 84), firstDate: addDays(now, 7), lastDate: addDays(now, 730));
              if (picked == null) return;
              setState(() {
                _q = _q.copyWith(targetDate: picked);
                if (_start case final s? when s.isAfter(addDays(picked, -7))) _start = null;
              });
            },
            child: Row(children: [
              const IconChip(icon: Icons.event_rounded),
              const SizedBox(width: 12),
              Expanded(child: Text(d == null ? 'Pick a date' : DateFormat('EEEE d MMMM y').format(d), style: AppType.title)),
              if (d != null) SIconButton(icon: Icons.close_rounded, label: 'No date', onPressed: () => setState(() => _q = _q.copyWith(clearTargetDate: true))),
            ]),
          ),
        ];
      case _Page.ability:
        return [
          _title('How long can you run without stopping?', 'Today, at a pace where you can still talk. A guess is fine.'),
          for (final a in RunAbility.values)
            _option('setup-run-${a.name}', a.label, _ability == a, () => _answer(() {
                  _ability = a;
                  _q = _q.copyWith(runAbility: a);
                })),
        ];
      case _Page.recency:
        return [
          _title('When did you last do regular cardio?', 'At least once a week for a few weeks.'),
          for (final r in CardioRecency.values)
            _option('setup-recency-${r.name}', r.label, _recency == r, () => _answer(() {
                  _recency = r;
                  _q = _q.copyWith(recency: r);
                })),
        ];
      case _Page.about:
        return _about(snap);
      case _Page.days:
        const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        final days = _q.preferredWeekdays;
        return [
          _title('Which days?', 'Two to six. One session each, and they stay on these days. A missed one stays open until Sunday.'),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (var d = 1; d <= 7; d++)
              SChip(
                key: ValueKey('setup-day-$d'),
                label: Text(names[d - 1]),
                selected: days.contains(d),
                onSelected: (on) => setState(() {
                  final next = {...days}..remove(d);
                  if (on) next.add(d);
                  if (next.length <= 6) _q = _q.copyWith(preferredWeekdays: next);
                }),
              ),
          ]),
          const SizedBox(height: 16),
          Text('${days.length} ${days.length == 1 ? 'session' : 'sessions'} a week', key: const ValueKey('setup-days-count'), style: AppType.title),
        ];
      case _Page.machines:
        final e = _q.equipment;
        return [
          _title('What can you use?', 'You can switch between these before every session.'),
          for (final m in CardioModality.values)
            _option('setup-machine-${m.name}', m.label, e.has(m), () => setState(() => _q = _q.copyWith(equipment: Equipment.fromJson({...e.toJson(), m.name: !e.has(m)}))), multi: true),
          for (final i in _q.validate()) Text(i, style: AppType.body.copyWith(color: AppColors.danger)),
        ];
      case _Page.start:
        final today = ref.watch(todayProvider), monday = addDays(weekStart(today), 7), s = _start;
        // A race needs at least a week before it.
        final last = _q.targetDate == null ? addDays(today, 180) : addDays(_q.targetDate!, -7);
        final options = [(today, 'Today'), (addDays(today, 1), 'Tomorrow'), if (monday != addDays(today, 1)) (monday, 'Next Monday')].where((o) => !o.$1.isAfter(last)).toList();
        final other = s != null && !options.any((o) => o.$1 == s);
        return [
          _title('When do you start?', 'Week 1 begins with your first training day from then on.'),
          for (final (d, name) in options)
            _option('setup-start-${name.split(' ').last.toLowerCase()}', name, s == d, () => _answer(() => _start = d), sub: DateFormat('EEEE d MMMM').format(d)),
          _option('setup-start-other', other ? DateFormat('EEEE d MMMM').format(s) : 'Another day', other, () async {
            final picked = await showDatePicker(context: context, initialDate: other ? s : (addDays(today, 7).isAfter(last) ? last : addDays(today, 7)), firstDate: today, lastDate: last);
            if (picked != null && mounted) await _answer(() => _start = picked);
          }, sub: other ? 'Tap to change' : 'Pick it in the calendar'),
        ];
      case _Page.review:
        return _review(snap);
    }
  }

  List<Widget> _about(CardioSnapshot? snap) {
    final s = _q.screening;
    void screen({bool? chest, bool? heart, bool? dizzy, Set<JointProblem>? joints}) => setState(() => _q = _q.copyWith(
        screening: Screening(chestPain: chest ?? s.chestPain, heartCondition: heart ?? s.heartCondition, dizziness: dizzy ?? s.dizziness, joints: joints ?? s.joints)));
    return [
      _title('Anything to look out for?', 'Tick what applies. Nothing here stops you; it shapes the plan.'),
      if (snap != null && (snap.age == null || snap.sex == null)) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text('Your heart-rate zones start from this. ${PlatformWords.health} does not have it.', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
        ),
        if (snap.age == null)
          TextField(
            key: const ValueKey('setup-age'),
            controller: _age,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Age', suffixText: 'years'),
            onChanged: (v) {
              final age = int.tryParse(v);
              if (age != null && age >= 10 && age <= 100) _q = _q.copyWith(age: age);
            },
          ),
        if (snap.sex == null) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (final v in BiologicalSex.values)
              SChip(key: ValueKey('setup-sex-${v.name}'), label: Text(v == BiologicalSex.male ? 'Male' : 'Female'), selected: _q.sex == v, onSelected: (_) => setState(() => _q = _q.copyWith(sex: v))),
          ]),
        ],
        const SizedBox(height: 20),
      ],
      _option('setup-chest', 'Chest pain, during activity or at rest', s.chestPain, () => screen(chest: !s.chestPain), multi: true),
      _option('setup-heart', 'A heart condition, told by a doctor', s.heartCondition, () => screen(heart: !s.heartCondition), multi: true),
      _option('setup-dizzy', 'Dizzy or faint during exercise', s.dizziness, () => screen(dizzy: !s.dizziness), multi: true),
      if (s.needsClearance)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SCard(
            key: const ValueKey('setup-clearance'),
            accent: AppColors.warning,
            child: Text('Please see a doctor before you start. You can still make the plan, but get their yes first.', style: AppType.body),
          ),
        ),
      const SectionTitle('Joints that complain'),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final j in JointProblem.values)
          SChip(key: ValueKey('setup-joint-${j.name}'), label: Text(j.label), selected: s.joints.contains(j), onSelected: (on) => screen(joints: on ? {...s.joints, j} : ({...s.joints}..remove(j)))),
      ]),
      const SectionTitle('Smoking'),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final v in Smoking.values) SChip(key: ValueKey('setup-smoking-${v.name}'), label: Text(v.label), selected: _q.smoking == v, onSelected: (_) => setState(() => _q = _q.copyWith(smoking: v))),
      ]),
    ];
  }

  StartingLevel _level(CardioSnapshot? snap) => levelFromSnapshot(_q, snap);

  bool _base(CardioSnapshot? snap) => aerobicBase(snap, ref.read(importedSessionsProvider).value ?? const []);

  List<Widget> _review(CardioSnapshot? snap) {
    final DateTime from = _start!;
    final level = _level(snap), race = _q.raceGoal;
    final fits = race == null ? null : checkFeasibility(goal: race, level: level.level, runAbility: _q.runAbility, sessionsPerWeek: _q.sessionsPerWeek, start: from, targetDate: _q.targetDate);
    final plan = generatePlan(PlanInput(questionnaire: _q, level: level.level, start: CardioPlanSpec.firstWeek(_q, from), bodyKg: ref.watch(latestBodyWeightProvider).value?.kg, baseReady: _base(snap)));
    final first = plan.weeks.first.sessions.where((s) => !plan.dateOf(s).isBefore(from)).firstOrNull ?? plan.weeks.elementAtOrNull(1)?.sessions.firstOrNull;
    final last = plan.weeks.last;
    int longest(PlanWeek w) => w.sessions.fold(0, (a, s) => s.minutes > a ? s.minutes : a);
    return [
      _title(plan.title, '${_q.sessionsPerWeek} sessions a week.'),
      if (fits != null && !fits.feasible)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SCard(
            key: const ValueKey('setup-too-soon'),
            accent: AppColors.warning,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('That date is too soon', style: AppType.title),
              const SizedBox(height: 6),
              Text('The ${race!.label} safely takes you about ${fits.minWeeks}–${fits.maxWeeks} weeks. You have ${fits.weeksAvailable}.', style: AppType.body.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              SButton(key: const ValueKey('setup-use-date'), compact: true, label: 'Move it to ${DateFormat('d MMMM').format(fits.proposedDate!)}', onPressed: () => setState(() => _q = _q.copyWith(targetDate: fits.proposedDate))),
              if (fits.intermediateGoal case final g?) ...[
                const SizedBox(height: 8),
                SButton(key: const ValueKey('setup-use-goal'), compact: true, variant: SButtonVariant.secondary, label: 'Do the ${g.label} by then', onPressed: () => setState(() => _q = _q.copyWith(raceGoal: g))),
              ],
            ]),
          ),
        ),
      SCard(
        key: const ValueKey('setup-level'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Starting level', style: AppType.title)),
            Text('${level.level} of 10', key: const ValueKey('setup-level-value'), style: AppType.number),
          ]),
          const SizedBox(height: 10),
          SProgressBar(value: level.level / 10, height: 8),
          const SizedBox(height: 10),
          Text('From what you answered${level.parts.length > 3 ? ' and what ${PlatformWords.health} knows' : ''}. It decides how much you begin with, not how far you get.', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
        ]),
      ),
      const SizedBox(height: 12),
      SCard(
        key: const ValueKey('setup-phases'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('The way there', style: AppType.title),
          const SizedBox(height: 12),
          PhaseBar(phases: plan.phases, weeks: plan.weeks.length),
          for (final p in plan.phases)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${p.name}  ', style: AppType.body.copyWith(fontWeight: FontWeight.w700)),
                TextSpan(text: '${weeksText(p)}. ${p.purpose}', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
              ])),
            ),
          const SizedBox(height: 12),
          Text('Longest session: ${longest(plan.weeks.first)} min in week 1, ${longest(last)} min at the end.', style: AppType.bodyS),
        ]),
      ),
      if (first != null) ...[
        const SizedBox(height: 12),
        SCard(
          key: const ValueKey('setup-first'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SLabel('First: ${DateFormat('EEEE d MMMM').format(plan.dateOf(first))}'),
            const SizedBox(height: 6),
            Text(sessionTitle(first), style: AppType.title),
            const SizedBox(height: 4),
            Text(sessionInstruction(first), style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
          ]),
        ),
      ],
      if (_q.screening.needsClearance)
        Padding(padding: const EdgeInsets.only(top: 12), child: Text('See a doctor before the first session.', style: AppType.body.copyWith(color: AppColors.ink(AppColors.warning, on: AppColors.background)))),
    ];
  }

  Future<void> _adjust() async {
    final spec = ref.read(cardioPlanSpecProvider).value;
    if (spec == null || _saving) return;
    setState(() => _saving = true);
    await ref.read(cardioPlanControllerProvider).adjust(spec, _q);
    Haptics.success();
    if (mounted) context.pop();
  }

  Future<void> _create() async {
    if (_saving) return;
    if (ref.read(cardioPlanSpecProvider).value != null) {
      final yes = await showAppDialog<bool>(
        context: context,
        builder: (ctx) => AppDialog(
          stacked: true,
          title: 'Replace your plan?',
          message: 'The new one starts ${DateFormat('EEEE d MMMM').format(_start!)}, at week 1, and the old one ends now. The sessions you did stay in your history.',
          actions: [
            SButton(key: const ValueKey('setup-replace'), label: 'Replace it', onPressed: () => Navigator.pop(ctx, true)),
            SButton(label: 'Keep the old one', variant: SButtonVariant.secondary, background: ctx.tokens.track, onPressed: () => Navigator.pop(ctx, false)),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    setState(() => _saving = true);
    final snap = ref.read(cardioSnapshotProvider).value;
    await ref.read(cardioPlanControllerProvider).create(_q, level: _level(snap).level, now: ref.read(clockProvider)(), from: _start!, bodyKg: ref.read(latestBodyWeightProvider).value?.kg, baseReady: _base(snap));
    Haptics.success();
    if (mounted) context.go(Routes.cardio);
  }
}
