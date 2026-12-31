import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/diagnostics/error_log.dart';
import '../../watch/data/watch_channel.dart';
import '../../watch/domain/watch_protocol.dart' show watchLastKey;
import '../domain/cardio_run.dart';
import '../domain/conversion.dart';
import '../domain/intensity_options.dart';
import '../domain/modality.dart';
import '../domain/plan_config.dart';
import '../domain/plan_json.dart';
import '../domain/plan_models.dart';
import '../domain/session_analysis.dart';
import '../domain/max_hr.dart';
import '../domain/zones.dart';
import 'cardio_plan.dart';
import 'cardio_providers.dart';
import 'cardio_rewards.dart';
import 'imported_providers.dart';
import 'imported_session_repository.dart';

/// The cardio session that is running, with what the phone needs to store it at the end. It is one setting, so it survives the app being closed,
/// and finishing it stores the session and clears this in one go.
class CardioLive {
  const CardioLive({required this.run, required this.planned, this.planId, this.byWatch = false, required this.marks});
  final CardioRun run;
  final PlannedSession planned;
  final String? planId;

  /// Started on the watch.
  final bool byWatch;
  final List<RunMark> marks;

  static const setting = 'cardio_live';

  /// The clock of the run changed at [at].
  CardioLive changed(CardioRun next, DateTime at) => CardioLive(
        run: next,
        planned: planned,
        planId: planId,
        byWatch: byWatch,
        marks: [...marks, (at: at, plan: next.planSeconds(at), moving: !next.isPaused)],
      );

  String encode() => jsonEncode({
        'run': run.toJson(),
        'planned': plannedSessionToJson(planned),
        'plan': ?planId,
        'watch': byWatch,
        'marks': [for (final m in marks) [m.at.millisecondsSinceEpoch, m.plan, if (m.moving) 1 else 0]],
      });

  static CardioLive? decode(String? raw) {
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, Object?>;
      return CardioLive(
        run: CardioRun.fromJson(j['run'])!,
        planned: plannedSessionFromJson(j['planned']! as Map<String, Object?>),
        planId: j['plan'] as String?,
        byWatch: j['watch'] == true,
        marks: [
          for (final m in (j['marks']! as List<Object?>).cast<List<Object?>>())
            (at: DateTime.fromMillisecondsSinceEpoch((m[0]! as num).round()), plan: (m[1]! as num).round(), moving: m[2] == 1),
        ],
      );
    } catch (_) {
      return null;
    }
  }
}

final cardioLiveProvider = StreamProvider<CardioLive?>((ref) => ref.watch(databaseProvider).watchSettings().map((m) => m[CardioLive.setting]).distinct().map(CardioLive.decode));

/// What the watch last said while it records a run.
class CardioBeat {
  const CardioBeat({required this.runId, required this.at, this.bpm, this.kcal = 0, this.zone = 0, this.metres = 0});
  final String runId;
  final DateTime at;
  final int? bpm;
  final int kcal, zone;
  final double metres;

  static const fresh = Duration(seconds: 75);

  /// The watch speaks at least every five seconds. After this much silence its last number is no longer the heart rate of the moment.
  static const current = Duration(seconds: 20);

  CardioBeat withoutBpm() => CardioBeat(runId: runId, at: at, kcal: kcal, metres: metres);
}

class CardioBeatNotifier extends Notifier<CardioBeat?> {
  Timer? _end, _old;
  @override
  CardioBeat? build() {
    ref.onDispose(() {
      _end?.cancel();
      _old?.cancel();
    });
    return null;
  }

  void set(CardioBeat? b) {
    state = b;
    _end?.cancel();
    _old?.cancel();
    if (b == null) return;
    _old = Timer(CardioBeat.current, () => state = b.withoutBpm());
    _end = Timer(CardioBeat.fresh, () => state = null);
  }
}

final cardioBeatProvider = NotifierProvider<CardioBeatNotifier, CardioBeat?>(CardioBeatNotifier.new);

final _random = Random.secure();
String newRunId() => 'c-${[for (var i = 0; i < 16; i++) _random.nextInt(256).toRadixString(16).padLeft(2, '0')].join()}';

/// Starts, follows and stores a cardio session. The phone's screen and the watch's commands both come through here.
class CardioRunner {
  CardioRunner(this._ref);
  final Ref _ref;

  /// Under this a session is not kept: started by accident.
  static const minSeconds = 60;

  /// How long the rewards wait for what the watch measured, when it was finished on the phone.
  static const watchWait = Duration(seconds: 6);

  /// A session the watch recorded but never reported is put into Health from here after this.
  static const giveUp = Duration(hours: 12);

  static const _kRecording = 'cardio_recording';

  AppDatabase get _db => _ref.read(databaseProvider);
  DateTime get _now => _ref.read(clockProvider)();
  ImportedSessionRepository get _repo => _ref.read(importedSessionRepositoryProvider);

  Future<void> _queue = Future.value();
  final _arrived = <String, Completer<void>>{};
  final _completing = <int, Future<CardioSummary?>>{};
  DateTime? _seenAt;

  /// One change at a time: a tap here and a command from the watch can come together.
  Future<T> _locked<T>(Future<T> Function() f) {
    final done = _queue.then((_) => f());
    _queue = done.then((_) {}, onError: (_) {});
    return done;
  }

  Future<CardioLive?> current() async => CardioLive.decode(await _db.getSetting(CardioLive.setting));

  // ---- start ----

  /// Starts [session] (already on its machine) now.
  Future<CardioRun> start(PlannedSession session, {String? key, Intensity? option, double bias = 0}) async {
    final zones = _ref.read(bodyZonesProvider).of(session.modality), now = _now;
    final run = buildRun(session, zones, id: newRunId(), at: now, key: key, option: option?.name, bias: bias);
    await _begin(CardioLive(
      run: run,
      planned: session,
      planId: key == null ? null : (await _ref.read(cardioPlanSpecProvider.future))?.id,
      marks: [(at: now, plan: 0, moving: true)],
    ));
    return run;
  }

  /// A run that was started on the watch, perhaps long ago with the phone out of reach.
  Future<void> startedOnWatch(CardioRun run) async {
    if (await _repo.idOf(run.id) != null) return;
    final spec = await _ref.read(cardioPlanSpecProvider.future), plan = _ref.read(cardioPlanProvider);
    final machine = CardioModality.fromName(run.machine) ?? CardioModality.outdoorRun;
    final inPlan = spec == null || run.key == null ? null : plan?.weeks.expand((w) => w.sessions).where((s) => s.key == run.key).firstOrNull;
    final option = Intensity.fromName(run.option);
    PlannedSession session;
    if (inPlan != null) {
      final options = option == null ? null : _ref.read(intensityOptionsProvider(run.key!));
      session = convertSession(options?.of(option!).session ?? inPlan, machine);
    } else {
      session = easySession((run.totalSeconds / 60).round(), machine);
    }
    await _begin(CardioLive(run: run, planned: session, planId: inPlan == null ? null : spec!.id, byWatch: true, marks: [(at: run.startedAt, plan: 0, moving: true)]));
  }

  Future<void> _begin(CardioLive live) => _locked(() async {
        final before = await current();
        if (before != null && before.run.id == live.run.id) return;
        // One at a time; what was done of the other one is kept.
        if (before != null) await _finish(before, live.run.startedAt);
        await _db.putSetting(CardioLive.setting, live.encode());
      });

  // ---- while it runs ----

  Future<void> _change(String id, DateTime at, CardioRun Function(CardioRun) f) => _locked(() async {
        final live = await current();
        if (live == null || live.run.id != id) return;
        final next = f(live.run);
        if (identical(next, live.run)) return;
        await _db.putSetting(CardioLive.setting, live.changed(next, at).encode());
      });

  Future<void> pause(String id, {DateTime? at}) => _change(id, at ?? _now, (r) => r.pause(at ?? _now));
  Future<void> resume(String id, {DateTime? at}) => _change(id, at ?? _now, (r) => r.resume(at ?? _now));

  /// Skips [seconds] of the plan (null: the rest of the current step).
  Future<void> skip(String id, {int? seconds, DateTime? at}) => _change(id, at ?? _now, (r) {
        final by = seconds ?? r.at(at ?? _now).secondsLeft;
        return by <= 0 ? r : r.skip(by);
      });

  /// The watch records [id].
  Future<void> watchRecords(String id, DateTime at) async {
    if (_seenAt != null && at.difference(_seenAt!) < const Duration(minutes: 1) && !at.isBefore(_seenAt!)) return;
    _seenAt = at;
    await _db.putSetting(_kRecording, '$id|${at.millisecondsSinceEpoch}');
  }

  Future<bool> _isRecording(String id) async {
    final p = (await _db.getSetting(_kRecording))?.split('|');
    return p != null && p.length == 2 && p[0] == id && _now.difference(DateTime.fromMillisecondsSinceEpoch(int.tryParse(p[1]) ?? 0)) < const Duration(hours: 4);
  }

  // ---- the end ----

  Future<void> discard(String id) => _locked(() async {
        final live = await current();
        if (live?.run.id != id) return;
        await _drop(live!);
      });

  Future<void> _drop(CardioLive live) => _db.transaction(() async {
        await _db.deleteSetting(CardioLive.setting);
        await _said({'sid': live.run.id, 'client': live.run.id, 'outcome': 'discarded', 'rec': false});
      });

  Future<void> _said(Map<String, Object?> last) => _db.putSetting(watchLastKey, jsonEncode(last));

  /// Stores the session and returns its id; null when it was too short to keep (or is not running). The rewards follow: [summaryOf].
  /// [stats] comes with a finish on the watch, which then has it in Health itself when [byWatch].
  Future<int?> finish(String id, {DateTime? at, RunStats? stats, bool? byWatch}) => _locked(() async {
        final live = await current();
        if (live == null || live.run.id != id) return _repo.idOf(id);
        final now = _now;
        return _finish(live, at != null && at.isBefore(now) ? at : now, stats: stats, byWatch: byWatch);
      });

  Future<int?> _finish(CardioLive live, DateTime at, {RunStats? stats, bool? byWatch}) async {
    final run = live.run, seconds = run.activeSeconds(at);
    if (seconds < minSeconds) {
      await _drop(live);
      return null;
    }
    // Paused at the end: it ended when the last pause began.
    final end = run.pausedAt != null && run.pausedAt!.isBefore(at) ? run.pausedAt! : at;
    final watch = byWatch ?? await _isRecording(run.id), inPlan = live.planId != null && run.key != null;
    final done = run.completionPct(end);
    final id = await _db.transaction(() async {
      final id = await _repo.insert(ImportedSessionsCompanion.insert(
        healthWorkoutId: run.id,
        activityType: run.activity,
        title: run.title,
        startedAt: run.startedAt,
        endedAt: end,
        durationSec: seconds,
        load: Value(live.planned.load * done / 100),
        importedAt: _now,
        origin: Value(watch ? 'watch' : 'phone'),
        planId: Value(inPlan ? live.planId : null),
        planKey: Value(inPlan ? run.key : null),
        planWeek: Value(inPlan ? live.planned.week : null),
        intensity: Value(inPlan ? run.option : null),
        plannedJson: Value(jsonEncode(plannedSessionToJson(live.planned))),
        completionPct: Value(done),
        healthSynced: const Value(false),
      ));
      if (id != null && stats != null) await _measured(id, run, stats);
      await _db.deleteSetting(CardioLive.setting);
      await _said({'sid': run.id, 'client': run.id, 'outcome': 'finished', 'rec': watch, 'end': end.millisecondsSinceEpoch});
      return id;
    });
    if (id == null) return _repo.idOf(run.id);
    _completing[id] = _complete(id, live, end, waits: watch && stats == null);
    return id;
  }

  /// Puts what was measured into the stored session.
  Future<void> _measured(int id, CardioRun run, RunStats s) async {
    final row = (await _repo.byId(id))?.row;
    if (row == null) return;
    final zones = {for (final (i, sec) in s.zoneSeconds.indexed) if (sec > 0) i + 1: sec};
    var drift = s.drift;
    if (drift == null && s.points.length > 2 && run.zones.length == 5) {
      final span = row.endedAt.difference(row.startedAt).inMilliseconds;
      drift = analyzeSession(
        samples: [for (final (i, bpm) in s.points.indexed) if (bpm > 0) HrSample(row.startedAt.add(Duration(milliseconds: span * i ~/ (s.points.length - 1))), bpm.toDouble())],
        zones: _zonesOf(run),
        start: row.startedAt,
        end: row.endedAt,
      ).hrDriftPct;
    }
    await _repo.update(
      id,
      ImportedSessionsCompanion(
        avgHr: Value.absentIfNull(s.average),
        maxHr: Value.absentIfNull(s.max),
        kcal: Value.absentIfNull(s.kcal),
        distanceM: Value.absentIfNull(s.metres),
        hrDriftPct: Value.absentIfNull(drift),
        hrRecovery1m: Value.absentIfNull(s.recovery),
        zoneSecondsJson: zones.isEmpty ? const Value.absent() : Value(jsonEncode({for (final e in zones.entries) '${e.key}': e.value})),
        load: zones.isEmpty ? const Value.absent() : Value(zones.entries.fold<double>(0, (a, e) => a + e.value / 60 * (PlanConfig.zoneWeight[e.key] ?? 0))),
        inZonePct: Value.absentIfNull(s.inPct),
        aboveZonePct: Value.absentIfNull(s.abovePct),
        heartPoints: s.points.any((p) => p > 0) ? Value(s.points.join(',')) : const Value.absent(),
      ),
    );
  }

  /// The zones of a run as they were: each one's top is where the next begins.
  HrZones _zonesOf(CardioRun run) {
    final z = run.zones;
    return HrZones([for (var i = 0; i < 5; i++) HrZone(i + 1, z[i], i < 4 ? z[i + 1] : z[4] + (z[4] - z[3]))], restingHr: 60, maxHr: z[4] + (z[4] - z[3]), offsetBpm: 0);
  }

  /// The watch has finished recording [runId]: [saved] when the workout is in Health. False: this is not a run it knows.
  Future<bool> watchReported(String runId, {required bool saved, required RunStats stats, Map<String, Object?>? recorded}) => _locked(() async {
        final id = await _repo.idOf(runId);
        if (id == null) return false;
        final row = (await _repo.byId(id))!.row;
        await _measured(id, _shape(row), stats);
        if (saved) {
          await _repo.update(id, const ImportedSessionsCompanion(healthSynced: Value(true)));
        } else if (!row.healthSynced) {
          await _save(id, recorded: recorded);
        }
        final waiting = _arrived.putIfAbsent(runId, Completer.new);
        if (!waiting.isCompleted) waiting.complete();
        return true;
      });

  /// Enough of a stored run to read its measurements.
  CardioRun _shape(ImportedSession row) {
    final m = (_modality(row) ?? CardioModality.outdoorRun);
    return CardioRun(
      id: row.healthWorkoutId,
      title: row.title,
      activity: row.activityType,
      indoor: m != CardioModality.outdoorRun,
      steps: const [],
      startedAt: row.startedAt,
      zones: [for (final z in _ref.read(bodyZonesProvider).of(m).zones) z.low],
    );
  }

  CardioModality? _modality(ImportedSession row) => ImportedRecord(row).planned?.modality;

  /// Writes the session to Health with its own workout type.
  Future<void> _save(int id, {Map<String, Object?>? recorded}) async {
    final row = (await _repo.byId(id))?.row;
    if (row == null || row.healthSynced) return;
    final workout = {
      'activity': row.activityType,
      'indoor': _modality(row) != CardioModality.outdoorRun,
      'start': row.startedAt.millisecondsSinceEpoch,
      'end': row.endedAt.millisecondsSinceEpoch,
      'title': row.title,
      'kcal': ?row.kcal,
      'metres': ?row.distanceM,
      'effort': ?ImportedRecord(row).effort,
      ...?recorded,
    };
    // What a Wear OS watch measured can arrive with no screen open; its own channel is there then, the other one is not.
    final ok = recorded != null ? await _ref.read(watchChannelProvider).save(workout) : await _ref.read(cardioHealthSourceProvider).saveWorkout(workout);
    if (ok) await _repo.update(id, const ImportedSessionsCompanion(healthSynced: Value(true)));
  }

  Future<CardioSummary?> _complete(int id, CardioLive live, DateTime end, {required bool waits}) async {
    try {
      final row = (await _repo.byId(id))!.row;
      if (waits) {
        await _arrived.putIfAbsent(live.run.id, Completer.new).future.timeout(watchWait, onTimeout: () {});
      } else if (row.origin == 'phone') {
        // No watch recorded it, but another one may have been writing the heart rate to Health.
        final samples = await _ref.read(cardioHealthSourceProvider).heartRateSamples(live.run.startedAt, end.add(const Duration(seconds: 75))).timeout(const Duration(seconds: 3), onTimeout: () => const []);
        final stats = measureRun(live.run, live.marks, samples, end);
        if (stats != null) await _measured(id, live.run, stats);
        unawaited(_save(id).catchError((Object e, StackTrace st) => ErrorLog.instance.recordCaught(e, st)));
      }
      final summary = await _ref.read(cardioRewardsProvider).process(id);
      _ref.read(lastCardioSummaryProvider.notifier).set(summary);
      final last = CardioLiveLast.decode(await _db.getSetting(watchLastKey));
      if (summary != null && last?['sid'] == live.run.id) {
        await _said({...last!, 'xp': summary.xp, 'streak': summary.streakAfter, if (summary.levelAfter > summary.levelBefore) 'level': summary.levelAfter});
      }
      return summary;
    } catch (e, st) {
      ErrorLog.instance.recordCaught(e, st);
      return null;
    }
  }

  /// What the session [id] earned, once it is known (null: earlier than this launch).
  Future<CardioSummary?> summaryOf(int id) => _completing[id] ?? Future.value();

  /// At launch: sessions whose rewards or whose place in Health were cut short by the app being closed.
  Future<void> settle() async {
    final now = _now;
    for (final r in await _repo.all()) {
      if (!r.isOwn || now.difference(r.end) > const Duration(days: 7) || _completing.containsKey(r.id)) continue;
      if (r.row.xpEarned == 0) await _ref.read(cardioRewardsProvider).process(r.id);
      if (!r.row.healthSynced && (r.row.origin == 'phone' || now.difference(r.end) > giveUp)) await _save(r.id);
    }
  }
}

abstract final class CardioLiveLast {
  static Map<String, Object?>? decode(String? raw) {
    try {
      return raw == null ? null : (jsonDecode(raw) as Map).cast<String, Object?>();
    } catch (_) {
      return null;
    }
  }
}

final cardioRunnerProvider = Provider((ref) => CardioRunner(ref));
