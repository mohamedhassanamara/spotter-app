import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/dates.dart';
import '../../readiness/domain/readiness.dart' show ReadinessBand;
import '../domain/adaptation.dart';
import '../domain/adjustments.dart';
import '../domain/cardio_config.dart';
import '../domain/intensity_options.dart';
import '../domain/leg_days.dart';
import '../domain/modality.dart';
import '../domain/plan_days.dart';
import '../domain/plan_generator.dart';
import '../domain/plan_models.dart';
import '../domain/questionnaire.dart';
import '../domain/replan.dart';
import '../domain/schedule.dart';
import '../domain/week_model.dart';
import '../domain/zones.dart';
import 'cardio_providers.dart';
import 'cardio_settings.dart';
import 'cardio_snapshot.dart';
import 'imported_providers.dart';
import 'imported_session_repository.dart';

/// What is stored of a plan: the answers and what was known about the body on the day it was made. The plan itself is always worked out again
/// from these and the weekly re-plans, so it is the same on every launch, and weeks that have passed never change.
@immutable
class CardioPlanSpec {
  const CardioPlanSpec({required this.id, required this.questionnaire, required this.level, required this.created, this.begins, this.bodyKg, this.baseReady = false, this.events = const []});

  /// Sessions carry it, so a new plan never counts what was done in the one before.
  final String id;
  final Questionnaire questionnaire;
  final int level;

  /// The day it begins, as chosen. Sessions of the first week that fall before it are not part of the plan (never "missed").
  final DateTime created;
  final double? bodyKg;
  final bool baseReady;

  /// Weekly re-plans so far, oldest first.
  final List<ReplanEvent> events;

  /// The Monday of its first week, when that is not the week it was made in (see [firstWeek]).
  final DateTime? begins;

  /// Plan weeks are calendar weeks, Monday to Sunday.
  DateTime get start => begins ?? weekStart(created);

  /// The first day of the plan.
  DateTime get firstDay => created.isAfter(start) ? created : start;

  /// The week a plan beginning on [today] has as its first: this one, or the next when none of the chosen days is left (an empty first week would be a week lost).
  static DateTime firstWeek(Questionnaire q, DateTime today) {
    final week = weekStart(today), days = q.preferredWeekdays;
    return days.isEmpty || days.any((d) => d >= today.weekday) ? week : addDays(week, 7);
  }

  PlanInput get input => PlanInput(questionnaire: questionnaire, level: level, start: start, bodyKg: bodyKg, baseReady: baseReady);

  CardioPlanSpec copyWith({Questionnaire? questionnaire, List<ReplanEvent>? events, DateTime? begins}) =>
      CardioPlanSpec(id: id, questionnaire: questionnaire ?? this.questionnaire, level: level, created: created, begins: begins ?? this.begins, bodyKg: bodyKg, baseReady: baseReady, events: events ?? this.events);

  static const setting = 'cardio_plan';

  String encode() => jsonEncode({
        'v': 1,
        'id': id,
        'q': questionnaire.toJson(),
        'level': level,
        'created': created.toIso8601String(),
        'begins': ?begins?.toIso8601String(),
        'kg': ?bodyKg,
        'base': baseReady,
        'events': [for (final e in events) e.toJson()],
      });

  static CardioPlanSpec? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw) as Map<String, Object?>;
      return CardioPlanSpec(
        id: j['id']! as String,
        questionnaire: Questionnaire.fromJson(j['q']! as Map<String, Object?>),
        level: (j['level']! as num).toInt(),
        created: DateTime.parse(j['created']! as String),
        begins: DateTime.tryParse(j['begins'] as String? ?? ''),
        bodyKg: (j['kg'] as num?)?.toDouble(),
        baseReady: j['base'] == true,
        events: [for (final e in (j['events'] as List<Object?>? ?? const [])) ReplanEvent.fromJson(e! as Map<String, Object?>)],
      );
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) => other is CardioPlanSpec && other.encode() == encode();
  @override
  int get hashCode => encode().hashCode;
}

class CardioPlanController {
  CardioPlanController(this._db);
  final AppDatabase _db;

  /// A new plan, made [now] and beginning on [from] (that day when not given): earlier re-plans and skips belonged to the old one.
  Future<CardioPlanSpec> create(Questionnaire q, {required int level, required DateTime now, DateTime? from, double? bodyKg, bool baseReady = false}) async {
    final first = dateOnly(from ?? now);
    final spec = CardioPlanSpec(id: 'p${now.millisecondsSinceEpoch}', questionnaire: q, level: level, created: first, begins: CardioPlanSpec.firstWeek(q, first), bodyKg: bodyKg, baseReady: baseReady);
    await _db.transaction(() async {
      await _db.putSetting(CardioPlanSpec.setting, spec.encode());
      await _db.deleteSetting(CardioSettings.kSkipped);
      final c = CardioSettingsController(_db);
      if (q.age != null) await c.setAge(q.age!);
      if (q.sex != null) await c.setSex(q.sex!);
    });
    return spec;
  }

  /// Other days or other machines for the plan that is running: its week, level and changes so far stay, and what was done or skipped goes
  /// with the session that takes its place.
  Future<void> adjust(CardioPlanSpec spec, Questionnaire q) async {
    final next = spec.copyWith(questionnaire: q);
    final map = remapKeys(applyReplans(spec.input, spec.events), applyReplans(next.input, next.events));
    await _db.transaction(() async {
      for (final r in await (_db.select(_db.importedSessions)..where((t) => t.planId.equals(spec.id))).get()) {
        final to = map[r.planKey];
        if (to != null && to != r.planKey) await (_db.update(_db.importedSessions)..where((t) => t.id.equals(r.id))).write(ImportedSessionsCompanion(planKey: Value(to)));
      }
      final skipped = CardioSettings.fromMap({CardioSettings.kSkipped: ?await _db.getSetting(CardioSettings.kSkipped)}).skippedKeys;
      final settings = CardioSettingsController(_db);
      await _db.deleteSetting(CardioSettings.kSkipped);
      for (final k in skipped) {
        await settings.skipSession(map[k] ?? k);
      }
      await _db.putSetting(CardioPlanSpec.setting, next.encode());
    });
  }

  /// A plan made before [CardioPlanSpec.firstWeek] was asked, still in its empty first week, begins next Monday too.
  Future<void> settleStart(CardioPlanSpec spec, DateTime begins) => _db.putSetting(CardioPlanSpec.setting, spec.copyWith(begins: begins).encode());

  Future<void> addReplan(CardioPlanSpec spec, ReplanEvent e) => _db.putSetting(CardioPlanSpec.setting, spec.copyWith(events: [...spec.events, e]).encode());

  /// The plan goes; the sessions done stay in the history.
  Future<void> end() async {
    await _db.deleteSetting(CardioPlanSpec.setting);
    await _db.deleteSetting(CardioSettings.kSkipped);
  }
}

final cardioPlanControllerProvider = Provider((ref) => CardioPlanController(ref.watch(databaseProvider)));

final cardioPlanSpecProvider = StreamProvider<CardioPlanSpec?>((ref) => ref.watch(databaseProvider).watchSettings().map((m) => m[CardioPlanSpec.setting]).distinct().map(CardioPlanSpec.decode));

final cardioPlanProvider = Provider<CardioPlan?>((ref) {
  final spec = ref.watch(cardioPlanSpecProvider).value;
  return spec == null ? null : applyReplans(spec.input, spec.events);
});

/// The sessions done in the current plan.
final planRecordsProvider = Provider<List<ImportedRecord>>((ref) {
  final id = ref.watch(cardioPlanSpecProvider.select((s) => s.value?.id));
  if (id == null) return const [];
  return [for (final r in ref.watch(importedSessionsProvider).value ?? const <ImportedRecord>[]) if (r.row.planId == id && r.planned != null) r];
});

/// Half of a session is enough to call it done; less than that and it stays open.
const doneFromPct = 50.0;

/// Less than half of what it was meant to be: it is kept, with its minutes and XP, but it is not called done.
bool cutShort(ImportedRecord r) => (r.row.completionPct ?? 100) < doneFromPct;

/// Finished sessions in the shape the adaptation rules read, oldest first.
final finishedCardioProvider = Provider<List<FinishedCardio>>((ref) => [
      for (final r in ref.watch(planRecordsProvider))
        FinishedCardio(
          planKey: r.row.planKey ?? 'adhoc-${r.id}',
          week: r.row.planWeek ?? 0,
          date: r.end,
          type: r.planned!.type,
          modality: r.planned!.modality,
          completionPct: r.row.completionPct ?? 100,
          ladderStep: r.planned!.ladderStep,
          rating: r.rating,
          timeInZonePct: r.row.inZonePct,
          aboveZonePct: r.row.aboveZonePct,
          load: r.row.load ?? r.planned!.load,
          isGoalEvent: r.planned!.isGoalEvent,
          intensity: Intensity.fromName(r.row.intensity),
        ),
    ]);

/// Every session of the plan on its day, with where it stands. Nothing is moved: a session not done on its day stays open until Sunday.
final scheduledSessionsProvider = Provider<List<ScheduledSession>>((ref) {
  final plan = ref.watch(cardioPlanProvider);
  if (plan == null) return const [];
  return scheduleSessions(
    plan,
    today: ref.watch(todayProvider),
    completed: {
      for (final r in ref.watch(planRecordsProvider))
        if (r.row.planKey != null && (r.row.completionPct ?? 0) >= doneFromPct) r.row.planKey!: dateOnly(r.start),
    },
    skippedKeys: ref.watch(currentCardioSettingsProvider.select((s) => s.skippedKeys)),
    created: ref.watch(cardioPlanSpecProvider).value?.created,
  );
});

/// The day it is; moves on at midnight.
final todayProvider = Provider<DateTime>((ref) {
  ref.watch(dayTickProvider);
  return dateOnly(ref.watch(clockProvider)());
});

/// What today looks like.
class CardioToday {
  const CardioToday({this.session, this.doneToday = false, this.open = const [], this.next, this.legNote, bool near = true}) : _near = near;

  final bool _near;

  /// Today's session, still to do.
  final ScheduledSession? session;

  /// A plan session was done today.
  final bool doneToday;

  /// Sessions of earlier days this week that can still be done, oldest first.
  final List<ScheduledSession> open;

  /// The next one after today.
  final ScheduledSession? next;

  /// On a day without a session the next one may be done already, when it is less than a week away; a race stays on its day, and one session a day
  /// is enough.
  bool get canDoNext => next != null && _near && session == null && !doneToday && !next!.session.isGoalEvent;

  /// Said on a hard session when legs were trained today or yesterday.
  final String? legNote;
}

final cardioTodayProvider = Provider<CardioToday>((ref) {
  final today = ref.watch(todayProvider), all = ref.watch(scheduledSessionsProvider);
  final mine = all.where((s) => s.date == today).firstOrNull;
  final open = mine != null && mine.openOn(today) ? mine : null;
  final next = all.where((s) => s.date.isAfter(today) && s.openOn(today)).firstOrNull;
  return CardioToday(
    session: open,
    near: next != null && next.date.isBefore(addDays(today, 7)),
    doneToday: all.any((s) => s.doneOn == today),
    open: [for (final s in all) if (s.statusOn(today) == PlanStatus.missed) s],
    next: next,
    legNote: open != null && open.session.isHard && ref.watch(legsTrainedProvider) ? 'You trained legs in the last day. The easier version is fine today.' : null,
  );
});

/// A leg workout today or yesterday: enough weighted leg sets in what was really logged.
final legsTrainedProvider = Provider<bool>((ref) {
  final history = ref.watch(historyProvider).value, catalog = ref.watch(catalogProvider).value;
  if (history == null || catalog == null) return false;
  final from = addDays(ref.watch(todayProvider), -1);
  return isLegDay(weightedLegSets([
    for (final s in history.sessions)
      if (!s.startedAt.isBefore(from))
        for (final e in s.exercises)
          if (catalog[e.exerciseId] case final info?) LegSetInput(exerciseId: e.exerciseId, sets: e.workingSets.length, targets: info.targets),
  ]));
});

/// The week the plan is in, with its days.
final cardioWeekProvider = Provider.family<WeekModel?, int?>((ref, index) {
  final plan = ref.watch(cardioPlanProvider);
  if (plan == null) return null;
  return weekModel(plan, ref.watch(scheduledSessionsProvider), index ?? currentWeekIndex(plan, ref.watch(todayProvider)));
});

/// The person's zones; what was known last time while Health is still being read (or cannot be).
class BodyZones {
  const BodyZones({required this.restingHr, required this.maxHr, this.bikeOffset = CardioConfig.defaultBikeOffsetBpm});
  final double restingHr;
  final int maxHr;
  final double bikeOffset;

  static const setting = 'cardio_body';
  static const unknown = BodyZones(restingHr: CardioConfig.defaultRestingHr, maxHr: 187);

  /// The heart rate on a bike runs lower at the same effort.
  double offsetOf(CardioModality m) => m == CardioModality.bike ? bikeOffset : 0;
  HrZones of(CardioModality m) => HrZones.compute(restingHr: restingHr, maxHr: maxHr, offsetBpm: offsetOf(m));

  String encode() => '${restingHr.toStringAsFixed(1)}|$maxHr';
  static BodyZones? decode(String? raw) {
    final p = raw?.split('|');
    final rest = p == null || p.length != 2 ? null : double.tryParse(p[0]), max = rest == null ? null : int.tryParse(p![1]);
    return max == null ? null : BodyZones(restingHr: rest!, maxHr: max);
  }

  @override
  bool operator ==(Object other) => other is BodyZones && other.restingHr == restingHr && other.maxHr == maxHr && other.bikeOffset == bikeOffset;
  @override
  int get hashCode => Object.hash(restingHr, maxHr, bikeOffset);
}

final _keptBodyProvider = StreamProvider<BodyZones?>((ref) => ref.watch(databaseProvider).watchSettings().map((m) => m[BodyZones.setting]).distinct().map(BodyZones.decode));

final bodyZonesProvider = Provider<BodyZones>((ref) {
  final offset = ref.watch(currentCardioSettingsProvider.select((s) => s.bikeOffsetBpm));
  final CardioSnapshot? snap = ref.watch(cardioSnapshotProvider).value;
  final kept = ref.watch(_keptBodyProvider).value;
  final body = snap == null ? kept ?? BodyZones.unknown : BodyZones(restingHr: snap.restingHr, maxHr: snap.maxHr.bpm);
  if (snap != null && body.encode() != kept?.encode() && ref.watch(_keptBodyProvider).hasValue) {
    final db = ref.watch(databaseProvider);
    Future.microtask(() => db.putSetting(BodyZones.setting, body.encode()));
  }
  return BodyZones(restingHr: body.restingHr, maxHr: body.maxHr, bikeOffset: offset);
});

/// As planned, fitted to today, or a little more: the ways to do [ScheduledSession] today.
final intensityOptionsProvider = Provider.family<IntensityOptions?, String>((ref, key) {
  final spec = ref.watch(cardioPlanSpecProvider).value, plan = ref.watch(cardioPlanProvider);
  final planned = ref.watch(scheduledSessionsProvider).where((s) => s.session.key == key).firstOrNull?.session;
  if (spec == null || plan == null || planned == null) return null;
  final r = ref.watch(todayReadinessProvider), recovery = ref.watch(recoveryProvider);
  final readiness = r == null || r.calibrating ? null : r.band, score = r?.score?.toDouble();
  final adjusted = adjustForToday(planned, q: spec.questionnaire, readiness: readiness, readinessScore: score, recovery: recovery);
  final done = {for (final x in ref.watch(planRecordsProvider)) if (x.row.planKey != null) x.row.planKey!: x.row.load ?? x.planned!.load};
  final week = plan.weeks[planned.week - 1];
  final others = [for (final s in week.sessions) if (!s.isGoalEvent && s.key != key) done[s.key] ?? s.load].fold(0.0, (a, b) => a + b);
  // The last week that was not an easy one is what growth is measured against.
  final before = [for (final w in plan.weeks.take(planned.week - 1)) if (!w.isEasy) w.load];
  return buildIntensityOptions(
    planned,
    IntensityContext(
      weekLoadOthers: others,
      weekLoadCap: weeklyLoadCap(before.isEmpty ? week.load : before.last),
      redReadiness: readiness == ReadinessBand.red,
      fatiguedLegs: recovery != null && cardioLegMuscles.any((m) => recovery.of(m).pct < AdjustConfig.fatiguedLegsPct),
      readinessScore: score,
      adjustedSession: adjusted.session,
      adjustedReason: adjusted.reason,
      adjustedRest: adjusted.rest,
    ),
  );
});

/// An aerobic base: a VO2 max in the upper 60 % for age and sex, or four weeks in a row with plan sessions done.
bool aerobicBase(CardioSnapshot? body, Iterable<ImportedRecord> all) {
  if ((body?.vo2Percentile ?? 0) >= 40) return true;
  final weeks = {for (final r in all) if (r.row.durationSec >= 600) weekStart(r.start)};
  return weeks.any((w) => [1, 2, 3].every((i) => weeks.contains(addDays(w, 7 * i))));
}

/// The weekly re-plan: when a new plan week has begun, the weeks from it on are worked out again from what was really done, how it felt and how
/// the body is trending. Why is stored with it and shown for that week.
class CardioReplanner {
  CardioReplanner(this._ref);
  final Ref _ref;

  /// True when the plan changed.
  Future<bool> run() async {
    final spec = await _ref.read(cardioPlanSpecProvider.future), all = await _ref.read(importedSessionsProvider.future);
    final plan = _ref.read(cardioPlanProvider);
    if (spec == null || plan == null) return false;
    final first = CardioPlanSpec.firstWeek(spec.questionnaire, spec.created);
    if (spec.begins == null && spec.events.isEmpty && first != spec.start && _ref.read(todayProvider).isBefore(first) && _ref.read(planRecordsProvider).isEmpty) {
      await _ref.read(cardioPlanControllerProvider).settleStart(spec, first);
      return true;
    }
    final today = _ref.read(todayProvider), week = today.difference(plan.start).inDays ~/ 7 + 1;
    final last = spec.events.isEmpty ? 1 : spec.events.map((e) => e.fromWeek).reduce(math.max);
    if (week < 2 || week > plan.weeks.length || week <= last) return false;

    final finished = _ref.read(finishedCardioProvider), planned = plan.weeks[week - 2].sessions.where((s) => !s.isGoalEvent);
    // Days before the plan was made were never asked for.
    final asked = planned.where((s) => !plan.dateOf(s).isBefore(spec.created)).length;
    if (asked == 0 && week == 2) return false;
    final src = _ref.read(cardioHealthSourceProvider), from = addDays(today, -30);
    final vo2 = await src.vo2Max(from, today), rhr = await src.restingHr(from, today);
    final signals = replanSignals(
      history: finished,
      plannedLastWeek: asked,
      lastWeek: [for (final f in finished) if (f.week == week - 1 && !f.isGoalEvent) f],
      trend: fitnessTrend(vo2: [for (final v in vo2) DatedValue(v.from, v.value)], restingHr: [for (final v in rhr) DatedValue(v.from, v.value)], today: today),
      today: today,
    );
    final event = buildReplanEvent(current: plan, week: week, signals: signals, finished: finished)
        .copyWith(baseReady: spec.baseReady || aerobicBase(_ref.read(cardioSnapshotProvider).value, all));
    final after = applyReplans(spec.input, [...spec.events, event]);
    await _ref.read(cardioPlanControllerProvider).addReplan(spec, event.copyWith(notes: whatChanged(plan, after, week, event.notes)));
    return true;
  }
}

final cardioReplannerProvider = Provider((ref) => CardioReplanner(ref));
