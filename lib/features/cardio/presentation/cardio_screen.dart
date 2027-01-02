import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/platform/platform_words.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_live.dart';
import '../data/cardio_plan.dart';
import '../data/cardio_providers.dart';
import '../data/imported_providers.dart';
import '../data/imported_session_repository.dart';
import '../domain/cardio_run.dart';
import '../domain/engine_rank.dart';
import '../domain/plan_models.dart';
import '../domain/schedule.dart';
import '../domain/session_text.dart';
import '../domain/week_model.dart';
import '../../ranks/presentation/ladder_pill.dart';
import 'engine_orb.dart';
import 'imported_widgets.dart';
import 'run_widgets.dart';
import 'week_report_screen.dart';

/// The Cardio tab: what to do today and this week, the Engine, and what was done. The fitness numbers are in the Engine, the phases in the plan.
class CardioScreen extends ConsumerWidget {
  const CardioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Until the tab is first opened: subscribe to nothing. (Behind another tab Riverpod pauses it, and it keeps its last picture.)
    return OnceShown(builder: (context) => Scaffold(
      appBar: AppBar(title: const Text('Cardio')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom), children: const [
        _Program(),
        SectionHeader('Engine'),
        _EngineCard(),
        SectionHeader('Sessions'),
        _SessionList(),
      ]),
    ));
  }
}

/// The top of the tab: the running session, or today's, or the way to a plan.
class _Program extends ConsumerWidget {
  const _Program();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spec = ref.watch(cardioPlanSpecProvider), live = ref.watch(cardioLiveProvider), records = ref.watch(importedSessionsProvider);
    if (!spec.hasValue || !live.hasValue || !records.hasValue) return const StableSlot(id: 'cardio-program', estimate: 320, child: null);
    final running = live.value, plan = ref.watch(cardioPlanProvider);
    return StableSlot(
      id: 'cardio-program',
      estimate: 320,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (running != null) ...[_LiveCard(live: running), const SizedBox(height: 12)],
        if (plan == null) ...[
          const _NoPlan(),
          if (running == null) ...[const SizedBox(height: 12), const _QuickCard()],
        ] else ...[
          if (running == null) ...[const _Today(), const SizedBox(height: 12)],
          const WeekReportCard(),
          _WeekCard(plan: plan),
          if (running == null) ...[const SizedBox(height: 12), const _QuickCard()],
        ],
      ]),
    );
  }
}

/// The session that is running: its step and its clock; a tap opens it.
class _LiveCard extends ConsumerWidget {
  const _LiveCard({required this.live});
  final CardioLive live;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final beat = ref.watch(cardioBeatProvider), bpm = beat?.runId == live.run.id ? beat?.bpm : null;
    return GameCard(
      key: const ValueKey('cardio-live'),
      accent: AppColors.primary,
      glow: true,
      onTap: () => context.push(Routes.cardioLive),
      child: RunClock(run: live.run, builder: (context, now) {
        final p = live.run.at(now);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SLabel(live.run.isPaused ? 'Paused' : live.byWatch ? 'Running on your ${PlatformWords.watchShort}' : 'Running now'),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(p.isOver ? 'Plan done' : p.step.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.titleL)),
            Text(p.isOver ? '+${clockText(p.over!)}' : clockText(p.secondsLeft), style: AppType.displayL),
          ]),
          const SizedBox(height: 12),
          SessionShape(steps: live.run.steps, position: live.run.planSeconds(now), height: 56),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Text(live.run.title, style: AppType.bodyS.copyWith(color: AppColors.textSecondary))),
            if (bpm != null) ...[Icon(Icons.favorite_rounded, size: 16, color: AppColors.danger), const SizedBox(width: 4), Text('$bpm', style: AppType.title)],
          ]),
        ]);
      }),
    );
  }
}

class _NoPlan extends StatelessWidget {
  const _NoPlan();

  @override
  Widget build(BuildContext context) => GameCard(
        key: const ValueKey('cardio-no-plan'),
        accent: AppColors.primary,
        glow: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Build your engine', style: AppType.titleL.copyWith(fontSize: 26)),
          const SizedBox(height: 6),
          Text('A plan for your goal and your days, from where you are now. Run it from your ${PlatformWords.watchShort} or your phone, and it adjusts every week.', style: AppType.body.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          SButton(key: const ValueKey('cardio-build'), label: 'Build my plan', onPressed: () => context.push(Routes.cardioSetup)),
        ]),
      );
}

/// A session outside the plan: easy, on anything.
class _QuickCard extends StatelessWidget {
  const _QuickCard();

  @override
  Widget build(BuildContext context) => ListCard(children: [
        ListRow(
          key: const ValueKey('cardio-quick'),
          icon: Icons.play_arrow_rounded,
          iconColor: AppColors.primary,
          title: const Text('Start easy cardio'),
          subtitle: const Text('Outside the plan, any machine'),
          onTap: () => context.push(Routes.cardioPrep()),
        ),
      ]);
}

/// Today: the session with its Start, or that it is done, or rest; and what is still open from earlier in the week.
class _Today extends ConsumerWidget {
  const _Today();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(cardioTodayProvider), today = ref.watch(todayProvider);
    final s = d.session;
    final Widget card;
    if (s != null) {
      final zones = ref.watch(bodyZonesProvider).of(s.session.modality);
      card = GameCard(
        key: const ValueKey('cardio-today'),
        accent: AppColors.primary,
        glow: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: SLabel('Today')),
            MachineIcon(s.session.modality, size: 22, color: AppColors.textSecondary, semanticLabel: s.session.modality.label),
          ]),
          const SizedBox(height: 6),
          Text(sessionTitle(s.session), key: const ValueKey('cardio-today-title'), style: AppType.titleL.copyWith(fontSize: 26)),
          const SizedBox(height: 4),
          Text(sessionInstruction(s.session), style: AppType.body.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 14),
          SessionShape(steps: runSteps(s.session, zones), height: 64),
          if (d.legNote != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(d.legNote!, key: const ValueKey('cardio-legs'), style: AppType.bodyS.copyWith(color: AppColors.ink(AppColors.warning)))),
          const SizedBox(height: 16),
          SButton(key: const ValueKey('cardio-start'), label: 'Start', icon: Icons.play_arrow_rounded, onPressed: () => context.push(Routes.cardioPrep(s.session.key))),
        ]),
      );
    } else {
      final next = d.next;
      // The next one can be looked at, and done today.
      final early = d.canDoNext;
      card = GameCard(
        onTap: early ? () => context.push(Routes.cardioPrep(next!.session.key)) : null,
        key: ValueKey(d.doneToday ? 'cardio-done-today' : 'cardio-rest'),
        child: Row(children: [
          IconChip(icon: d.doneToday ? Icons.check_rounded : Icons.bedtime_rounded, color: d.doneToday ? AppColors.primary : AppColors.textSecondary, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.doneToday ? 'Done for today' : 'No cardio today', style: AppType.titleL.copyWith(fontSize: 20)),
              const SizedBox(height: 2),
              Text(
                next == null ? 'Nothing left in this plan.' : 'Next: ${sessionTitle(next.session)}, ${dayAway(next.date, today)}',
                key: const ValueKey('cardio-next'),
                style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
              ),
            ]),
          ),
          if (early) Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      card,
      if (d.open.isNotEmpty) ...[
        const SizedBox(height: 12),
        ListCard(children: [
          for (final o in d.open)
            ListRow(
              key: ValueKey('cardio-open-${o.session.key}'),
              icon: Icons.history_rounded,
              iconColor: AppColors.warning,
              title: Text(sessionTitle(o.session)),
              subtitle: Text('From ${dayName(o.date)}, open until Sunday'),
              onTap: () => _missed(context, ref, o),
            ),
        ]),
      ],
    ]);
  }

  Future<void> _missed(BuildContext context, WidgetRef ref, ScheduledSession o) async {
    final pick = await showAppSheet<bool>(
      context: context,
      builder: (ctx) => AppSheet(title: sessionTitle(o.session), subtitle: sessionInstruction(o.session), children: [
        SButton(key: const ValueKey('missed-do'), label: 'Do it now', icon: Icons.play_arrow_rounded, onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 10),
        SButton(key: const ValueKey('missed-skip'), label: 'Skip it', variant: SButtonVariant.secondary, onPressed: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (pick == true && context.mounted) context.push(Routes.cardioPrep(o.session.key));
    if (pick == false) await ref.read(cardioSettingsControllerProvider).skipSession(o.session.key);
  }
}

/// The plan's week, Monday to Sunday, and the way to the whole plan.
class _WeekCard extends ConsumerWidget {
  const _WeekCard({required this.plan});
  final CardioPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(cardioWeekProvider(null));
    if (w == null) return const SizedBox();
    final today = ref.watch(todayProvider), first = ref.watch(cardioPlanSpecProvider).value?.firstDay, t = context.tokens, note = plan.weeks[w.index - 1].note;
    return GameCard(
      key: const ValueKey('cardio-week'),
      onTap: () => context.push(Routes.cardioPlan),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(first != null && today.isBefore(first) ? 'Your plan starts ${dayAway(first, today)}' : 'This week', style: AppType.title),
              Text('${plan.name} · week ${w.index} of ${w.total}', key: const ValueKey('cardio-week-title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(color: t.textSecondary)),
            ]),
          ),
          Text('${w.doneCount} of ${w.plannedCount} done', key: const ValueKey('cardio-week-count'), style: AppType.title),
        ]),
        const SizedBox(height: 14),
        Row(children: [for (final d in w.days) Expanded(child: _Day(day: d, today: today))]),
        if (note != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(note, key: const ValueKey('cardio-week-note'), style: AppType.bodyS.copyWith(color: t.textSecondary))),
        const SizedBox(height: 14),
        const LadderPill(key: ValueKey('cardio-see-plan'), label: 'See the whole plan'),
      ]),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.today});
  final WeekDay day;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, s = day.session, status = s?.statusOn(today), isToday = day.date == today;
    final done = status == PlanStatus.done;
    return Semantics(
      label: '${dayName(day.date)}: ${s == null ? 'rest' : '${sessionTitle(s.session)}, ${status!.name}'}',
      excludeSemantics: true,
      child: Column(children: [
        Text(dayShort(day.date).substring(0, 1), style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: isToday ? AppColors.ink(AppColors.primary) : t.textSecondary)),
        const SizedBox(height: 6),
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? AppColors.primary : s == null ? null : t.raised,
            border: Border.all(width: 2, color: done || s == null ? Colors.transparent : isToday ? AppColors.primary : status == PlanStatus.missed ? AppColors.warning : Colors.transparent),
          ),
          child: done
              ? Icon(Icons.check_rounded, size: 20, color: t.onMint)
              : s == null
                  ? Container(width: 5, height: 5, decoration: BoxDecoration(color: t.textTertiary, shape: BoxShape.circle))
                  : Text('${s.session.minutes}', style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: status == PlanStatus.skipped ? t.textTertiary : t.text)),
        ),
      ]),
    );
  }
}

class _EngineCard extends ConsumerWidget {
  const _EngineCard();
  static const _hero = 'cardio-orb';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(cardioSnapshotProvider);
    // Not known yet is not the same as none.
    final loading = snapshot.isLoading && !snapshot.hasValue;
    final pct = snapshot.value?.vo2Percentile;
    final rank = pct == null ? null : engineRankFromPercentile(pct);
    final vo2 = snapshot.value?.vo2Max, rest = snapshot.value?.restingHrKnown == true ? snapshot.value!.restingHr.round() : null;
    final color = rank == null ? AppColors.textSecondary : AppColors.ink(engineColor(rank.tier));
    void ladder() => context.push(Routes.engineLadderFrom(_hero));
    // Built like the rank on Home: the badge and the pill open the ladder, the card opens the numbers behind it.
    return GameCard(
      key: const ValueKey('cardio-engine'),
      onTap: () => context.push(Routes.cardioEngine),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          GestureDetector(
            onTap: rank == null ? null : ladder,
            child: SizedBox.square(
              dimension: 96,
              child: Swap(
                id: loading ? 'loading' : rank?.tier ?? 'none',
                sized: false,
                alignment: Alignment.center,
                child: loading
                    ? const SkeletonBox(height: 72, width: 72, radius: 36)
                    : rank != null
                        ? Hero(tag: _hero, child: EngineOrbPlaceholder(rank: rank, size: 96))
                        : Center(child: Icon(Icons.local_fire_department_outlined, size: 40, color: AppColors.textTertiary)),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RollingText(loading ? ' ' : rank?.name ?? 'No Engine yet', textKey: const ValueKey('cardio-engine-name'), style: AppType.displayL.copyWith(fontSize: 26, color: color)),
              const SizedBox(height: 8),
              if (rank != null) RrBar(progress: rank.heat / 100, color: color, trailing: '${rank.heat.round()}°') else Text(loading ? ' ' : 'Needs a VO2 max reading', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 10),
              Pressable(key: const ValueKey('cardio-see-ladder'), onTap: ladder, child: const LadderPill()),
            ]),
          ),
        ]),
        Divider(height: 25, color: AppColors.outline),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Your fitness numbers', style: AppType.body.copyWith(fontWeight: FontWeight.w600)),
              Text(
                [if (vo2 != null) 'VO2 max ${vo2.toStringAsFixed(1)}', if (rest != null) 'resting heart rate $rest', if (vo2 == null && rest == null) 'VO2 max, resting heart rate, HRV, recovery'].join(' · '),
                key: const ValueKey('cardio-numbers'),
                style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
              ),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
        ]),
      ]),
    );
  }
}

/// What was done, newest first: the last few, then all of it with a filter by type.
class _SessionList extends ConsumerStatefulWidget {
  const _SessionList();

  @override
  ConsumerState<_SessionList> createState() => _SessionListState();
}

class _SessionListState extends ConsumerState<_SessionList> {
  static const _few = 3;
  String? _type;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final imported = ref.watch(importedSessionsProvider);
    return StableSlot(id: 'cardio-sessions', estimate: 96, child: imported.isLoading && !imported.hasValue ? null : _list(imported.value ?? const []));
  }

  Widget _list(List<ImportedRecord> records) {
    final all = records.reversed.toList();
    if (all.isEmpty) {
      return AppCard(key: const ValueKey('cardio-empty'), child: Text('Nothing yet. Your sessions show here with their zones and score.', style: TextStyle(color: AppColors.textSecondary)));
    }
    final types = <String, String>{for (final r in all) r.type: r.title};
    final shown = [for (final r in all) if (!_all || _type == null || r.type == _type) r].take(_all ? all.length : _few);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_all && types.length > 1)
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(key: const ValueKey('filter-all'), label: const Text('All'), selected: _type == null, onSelected: (_) => setState(() => _type = null))),
            for (final e in types.entries)
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(key: ValueKey('filter-${e.key}'), label: Text(e.value), selected: _type == e.key, onSelected: (_) => setState(() => _type = e.key))),
          ]),
        ),
      AppCard(
        key: const ValueKey('cardio-sessions'),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: SmoothColumn(children: [for (final r in shown) _SessionRow(key: ValueKey('row-${r.id}'), rec: r)]),
      ),
      if (all.length > _few)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: SButton(key: const ValueKey('cardio-all-sessions'), compact: true, variant: SButtonVariant.secondary, label: _all ? 'Show fewer' : 'Show all ${all.length}', onPressed: () => setState(() => _all = !_all)),
        ),
    ]);
  }
}

class _SessionRow extends ConsumerWidget {
  const _SessionRow({super.key, required this.rec});
  final ImportedRecord rec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = ref.watch(sessionScoreProvider(rec.id));
    return ListTile(
      key: ValueKey('session-${rec.id}'),
      leading: score == null ? const SizedBox(width: 32, height: 32) : ScoreOrb(label: score.label),
      title: Text(rec.title),
      subtitle: Text('${DateFormat('EEE d MMM').format(rec.start)} · ${durationText(rec.row.durationSec)}${rec.row.avgHr == null ? '' : ' · avg ${rec.row.avgHr!.round()} bpm'}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (rec.rating != null) Text(rec.rating!.emoji, style: const TextStyle(fontSize: 20)),
        if (score != null) Padding(padding: const EdgeInsets.only(left: 6), child: Text(score.label.label, key: ValueKey('session-label-${rec.id}'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
        const Icon(Icons.chevron_right_rounded),
      ]),
      onTap: () => context.push(Routes.cardioDetails(rec.id)),
    );
  }
}
