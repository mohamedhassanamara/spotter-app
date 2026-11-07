import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/dates.dart';
import '../../../core/providers.dart';
import '../domain/adaptation.dart';
import '../domain/replan.dart';
import 'cardio_history_providers.dart';
import 'cardio_message_provider.dart';
import 'cardio_plan_repository.dart';
import 'cardio_providers.dart';

/// The weekly re-plan: the first time a new plan week is open, the next weeks are regenerated from what the user actually did and
/// how their trends moved. The "What changed and why" notes are stored with the event.
class CardioReplanRunner {
  CardioReplanRunner(this._ref);
  final Ref _ref;

  /// Returns true when a re-plan was made.
  Future<bool> run() async {
    final spec = _ref.read(cardioPlanSpecProvider).value;
    final input = _ref.read(cardioPlanInputProvider);
    final plan = _ref.read(cardioPlanProvider);
    if (spec == null || input == null || plan == null) return false;
    final now = dateOnly(_ref.read(clockProvider)());
    final week = now.difference(dateOnly(spec.start)).inDays ~/ 7 + 1;
    if (week < 2 || week > plan.weeks.length) return false;
    final last = spec.events.isEmpty ? 1 : spec.events.map((e) => e.fromWeek).reduce(max);
    if (week <= last) return false;

    final finished = _ref.read(finishedCardioProvider);
    final lastWeek = [for (final f in finished) if (f.week == week - 1 && !f.isGoalEvent) f];
    final prevPlanned = plan.weeks[week - 2];
    final src = _ref.read(cardioHealthSourceProvider);
    final vo2 = await src.vo2Max(now.subtract(const Duration(days: 30)), now);
    final rhr = await src.restingHr(now.subtract(const Duration(days: 30)), now);
    final trend = fitnessTrend(
      vo2: [for (final v in vo2) DatedValue(v.from, v.value)],
      restingHr: [for (final v in rhr) DatedValue(v.from, v.value)],
      today: now,
    );
    final signals = replanSignals(
      history: finished,
      plannedLastWeek: prevPlanned.sessions.where((s) => !s.isGoalEvent).length,
      lastWeek: lastWeek,
      trend: trend,
      today: now,
    );
    var event = buildReplanEvent(current: plan, week: week, signals: signals, finished: finished);
    final after = applyReplans(input, [...spec.events, event]);
    final notes = whatChanged(plan, after, week, event.notes);

    // A one-line summary of last week, from the message library.
    final lib = await _ref.read(messageLibraryProvider.future);
    final minutes = lastWeek.fold<double>(0, (a, f) => a + f.completionPct / 100 * prevPlanned.sessions.firstWhere((s) => s.key == f.planKey, orElse: () => prevPlanned.sessions.first).minutes).round();
    final summary = lib.pick(
      lastWeek.length >= prevPlanned.sessions.length ? 'week_summary' : 'week_summary_missed',
      vars: {'sessions': lastWeek.length, 'minutes': minutes, 'next_change': notes.isEmpty ? 'Next week continues as planned.' : ''},
    );
    event = ReplanEvent(
      fromWeek: event.fromWeek,
      seedStep: event.seedStep,
      seedRef: event.seedRef,
      seedLongMin: event.seedLongMin,
      seedD: event.seedD,
      seedPeakLoad: event.seedPeakLoad,
      seedTempo: event.seedTempo,
      seedIntervals: event.seedIntervals,
      seedSprints: event.seedSprints,
      seedPush: event.seedPush,
      seedHardWeeks: event.seedHardWeeks,
      strict: event.strict,
      fast: event.fast,
      hold: event.hold,
      notes: [if (summary != null) summary.text, ...notes],
    );
    await _ref.read(cardioPlanControllerProvider).saveReplans([...spec.events, event]);
    return true;
  }
}

final cardioReplanRunnerProvider = Provider((ref) => CardioReplanRunner(ref));
