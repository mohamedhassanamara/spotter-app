import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/diagnostics/error_log.dart';
import '../../../core/domain/gym.dart';
import '../../../core/domain/dates.dart';
import '../../../core/domain/training.dart';
import '../../../core/theme/active_theme.dart';
import '../../../core/theme/native_palette.dart';
import '../../cardio/data/cardio_live.dart';
import '../../cardio/data/cardio_plan.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/data/cardio_rewards.dart' show lastCardioSummaryProvider;
import '../../cardio/data/imported_providers.dart';
import '../../cardio/domain/cardio_run.dart';
import '../../cardio/domain/conversion.dart';
import '../../cardio/domain/intensity_options.dart';
import '../../cardio/domain/modality.dart';
import '../../cardio/domain/plan_models.dart';
import '../../cardio/domain/schedule.dart' show PlanStatus, dayAway, dayName;
import '../../coach/domain/guardrail.dart';
import '../../widgets/data/widget_sync.dart' show recentTrainedDays, routineMinutes;
import '../../workout/data/session_repository.dart';
import '../../workout/data/set_logger.dart';
import '../../workout/data/workout_finisher.dart';
import '../../workout/domain/set_kinds.dart';
import '../../workout/presentation/rest_timer.dart';
import '../../workout/presentation/workout_actions.dart';
import '../domain/watch_protocol.dart';
import 'watch_channel.dart';
import 'watch_records.dart';

/// Settings → Apple Watch.
class WatchSettings {
  const WatchSettings({this.follow = true, this.saver = false, this.haptics = true});

  /// A workout started on the iPhone opens on the Watch and is recorded there.
  final bool follow;

  /// The Watch app saves battery from the start of a workout to its end.
  final bool saver;
  final bool haptics;

  static const kFollow = 'watch_follow', kSaver = 'watch_saver', kHaptics = 'watch_haptics';

  factory WatchSettings.fromMap(Map<String, String> m) => WatchSettings(follow: m[kFollow] != 'false', saver: m[kSaver] == 'true', haptics: m[kHaptics] != 'false');

  @override
  bool operator ==(Object other) => other is WatchSettings && other.follow == follow && other.saver == saver && other.haptics == haptics;
  @override
  int get hashCode => Object.hash(follow, saver, haptics);
}

final watchSettingsProvider = StreamProvider<WatchSettings>((ref) => ref.watch(databaseProvider).watchSettings().map(WatchSettings.fromMap).distinct());

class _Value<T> extends Notifier<T> {
  _Value(this._first);
  final T _first;
  @override
  T build() => _first;
  void set(T v) => state = v;
}

final watchStatusProvider = NotifierProvider<_Value<WatchStatus>, WatchStatus>(() => _Value(const WatchStatus()));

/// The live heart rate of the running workout (null when no Watch records it).
final watchBeatProvider = NotifierProvider<_Value<WatchBeat?>, WatchBeat?>(() => _Value<WatchBeat?>(null));

final watchSyncProvider = Provider<WatchSync>((ref) {
  final sync = WatchSync(ref);
  ref.onDispose(sync.dispose);
  return sync;
});

/// The iPhone's side of the Watch link: sends the workout as it stands after every change, and carries out what was done on the Watch.
class WatchSync {
  WatchSync(this._ref);
  final Ref _ref;

  static const _kAcked = 'watch_acked', _kClient = 'watch_client', _kLast = watchLastKey, _kZones = 'watch_zones';
  static const liveDelay = Duration(milliseconds: 120), planDelay = Duration(seconds: 2);

  /// Called when a workout was finished on the Watch: the app shows its summary once it is on screen.
  VoidCallback? onFinishedOnWatch;

  /// The same for a cardio session, with its id.
  void Function(int id)? onCardioFinishedOnWatch;

  StreamSubscription<Map<String, Object?>>? _events;
  Timer? _live, _plan, _beatEnd;
  Future<void> _queue = Future.value();

  /// Android: the watch woke the app without a screen ([watchMain] in main.dart). Health is out of reach then, so what it said last counts.
  bool background = false;
  bool _started = false, _disposed = false;
  int _rev = 0;
  int? _activeId;
  String? _cardioId;
  bool _seenActive = false;

  /// Sessions started from the Watch: it is recording already, nothing to open there.
  final _fromWatch = <int>{};
  String? _planJson;

  AppDatabase get _db => _ref.read(databaseProvider);
  SessionRepository get _repo => _ref.read(sessionRepositoryProvider);
  WatchChannel get _channel => _ref.read(watchChannelProvider);
  DateTime get _now => _ref.read(clockProvider)();

  void start() {
    if (_started) return;
    _started = true;
    _events = _channel.events.listen(_onEvent);
    unawaited(_channel.status().then((s) {
      if (!_disposed) _ref.read(watchStatusProvider.notifier).set(s);
      if (s.installed) replan();
    }));
    _ref.listen(activeSessionProvider, (_, next) {
      if (next.hasValue) unawaited(_onActive(next.value));
    }, fireImmediately: true);
    _ref.listen(cardioLiveProvider, (before, next) {
      if (next.hasValue) unawaited(_step(() => _onCardio(next.value, first: !(before?.hasValue ?? false))));
    }, fireImmediately: true);
    _ref.listen(lastCardioSummaryProvider, (_, _) => sendSoon());
    _ref.listen(currentSettingsProvider.select((s) => (s.restEndsAt, s.restTotalSeconds)), (_, _) => sendSoon());
    _ref.listen(watchSettingsProvider, (_, _) => sendSoon());
    // XP, records and the rank are known a moment after the workout has ended.
    _ref.listen(lastSummaryProvider, (_, s) {
      if (s != null && s.sessionId != _activeId) unawaited(_step(() => _ended(s.sessionId)));
    });
    // Listening also keeps them running with no screen open: a provider nobody listens to pauses, and waiting for it would never end.
    _ref.listen(settingsProvider, (_, _) {});
    for (final ProviderListenable<Object?> p in [routinesProvider, historyProvider, gymEquipmentProvider, catalogProvider, dayStreakProvider, todayReadinessProvider, bodyweightLoadedIdsProvider, programProvider, streakMarksProvider, cardioSnapshotProvider, scheduledSessionsProvider, bodyZonesProvider, cardioPlanSpecProvider, recoveryProvider]) {
      _ref.listen(p, (_, _) => replan());
    }
    ActiveTheme.notifier.addListener(sendSoon);
    unawaited(drain());
    _step(() => _ref.read(watchRecordsProvider).settle(_now));
  }

  void dispose() {
    _disposed = true;
    _live?.cancel();
    _plan?.cancel();
    _beatEnd?.cancel();
    unawaited(_events?.cancel());
    if (_started) ActiveTheme.notifier.removeListener(sendSoon);
  }

  bool get _there => _ref.read(watchStatusProvider).installed;

  Future<void> _step(Future<void> Function() f) async {
    try {
      await f();
    } catch (e, st) {
      if (!_disposed) ErrorLog.instance.recordCaught(e, st);
    }
  }

  // ---- iPhone → Watch ----

  Future<void> _onActive(ActiveSession? s) async {
    final before = _activeId, first = !_seenActive;
    _seenActive = true;
    _activeId = s?.session.id;
    sendSoon();
    if (before == _activeId) return;
    _ref.read(watchBeatProvider.notifier).set(null);
    if (before != null) {
      await _step(() => _ended(before));
      replan();
    }
    if (s != null && !first && !_fromWatch.contains(s.session.id) && _there && (await _settings()).follow) {
      await send();
      await _channel.launch();
    }
  }

  Future<void> _onCardio(CardioLive? live, {required bool first}) async {
    final before = _cardioId, id = live?.run.id;
    _cardioId = id;
    sendSoon();
    if (before == id) return;
    _ref.read(cardioBeatProvider.notifier).set(null);
    if (id == null) return replan();
    if (first || live!.byWatch || !_there || !(await _settings()).follow) return;
    await send();
    await _channel.launch(activity: live.run.activity, indoor: live.run.indoor);
  }

  /// Tells the Watch how a workout ended, so it stops recording: saved, or thrown away.
  Future<void> _ended(int sessionId) async {
    final row = await (_db.select(_db.sessions)..where((t) => t.id.equals(sessionId))).getSingleOrNull();
    final client = await _clientOf(sessionId);
    final summary = _ref.read(lastSummaryProvider);
    final done = row != null && row.status == 'finished';
    await _db.putSetting(
      _kLast,
      jsonEncode({
        'sid': '$sessionId',
        'client': ?client,
        'outcome': done ? 'finished' : 'discarded',
        // Who saves it to Apple Health: exactly one of the two.
        'rec': done && await _ref.read(watchRecordsProvider).isExpected(sessionId),
        if (done && row.endedAt != null) 'end': row.endedAt!.millisecondsSinceEpoch,
        if (done) 'xp': row.xpEarned,
        if (done && summary != null && summary.sessionId == sessionId) ...{
          'prs': summary.prs.length,
          'streak': summary.streakAfter,
          if (summary.levelAfter > summary.levelBefore) 'level': summary.levelAfter,
          if (summary.rankChanges.isNotEmpty) 'rank': '${summary.rankChanges.first.name}: ${summary.rankChanges.first.to}',
        },
      }),
    );
    sendSoon();
  }

  void sendSoon() {
    if (_disposed) return;
    _live?.cancel();
    _live = Timer(liveDelay, () => unawaited(_step(send)));
  }

  /// The routines as they would start now: worked out again a moment after anything they depend on changed, never during a workout.
  void replan() {
    if (_disposed) return;
    _plan?.cancel();
    _plan = Timer(planDelay, () => unawaited(_step(() async {
      if (!_there || _activeId != null || _cardioId != null) return;
      final json = jsonEncode(await buildPlan());
      if (json == _planJson) return;
      _planJson = json;
      await send(withPlan: true);
    })));
  }

  Future<void> send({bool withPlan = false}) async {
    if (!_there) return;
    await _channel.push(jsonEncode(await buildLive()), withPlan ? _planJson : null);
  }

  String _nameOf(ActiveExercise e) => e.row.displayName ?? _ref.read(catalogProvider).value?[e.row.exerciseId]?.name ?? e.row.exerciseId;
  List<LoggedSet> _lastOf(String id) =>
      _ref.read(historyProvider).value?.logsFor(id).where((l) => l.hasWorkingSets).lastOrNull?.workingSets.toList() ?? const [];

  @visibleForTesting
  Future<Map<String, Object?>> buildLive() async {
    final session = await _repo.loadActive();
    final settings = _ref.read(currentSettingsProvider), watch = await _settings();
    final client = session == null ? null : await _clientOf(session.session.id);
    final now = _now, rest = settings.restEndsAt, last = await _db.getSetting(_kLast);
    final zones = await _zones(), cardio = await _ref.read(cardioRunnerProvider).current();
    _rev = now.millisecondsSinceEpoch > _rev ? now.millisecondsSinceEpoch : _rev + 1;
    return {
      'v': watchProtocol,
      'rev': _rev,
      'palette': nativePalette(),
      'saver': watch.saver,
      'haptics': watch.haptics,
      'follow': watch.follow,
      'reasons': [for (final r in OverrideReason.values) {'id': r.name, 'label': r.label}],
      'zones': zones,
      if (session != null)
        'active': {
          ...watchSession(session, nameOf: _nameOf, gridOf: _gridOf, lastOf: _lastOf),
          'client': ?client,
          if (rest != null && rest.isAfter(now)) ...{'restEnd': rest.millisecondsSinceEpoch, 'restTotal': settings.restTotalSeconds ?? 0},
        },
      if (cardio != null) 'cardio': cardio.run.toJson(),
      if (last != null) 'last': jsonDecode(last),
      'acked': await _ackedIds(),
    };
  }

  /// As stored, not as last heard: the state that confirms a change made on the Watch must carry it.
  Future<WatchSettings> _settings() async => WatchSettings.fromMap({
        for (final k in const [WatchSettings.kFollow, WatchSettings.kSaver, WatchSettings.kHaptics]) k: ?await _db.getSetting(k),
      });

  /// The lower bounds of the heart-rate zones; empty while unknown.
  Future<List<int>> _zones() async {
    final kept = await _db.getSetting(_kZones) ?? '';
    final body = background ? null : _ref.read(cardioSnapshotProvider).value;
    if (body == null) return [for (final z in kept.split(',')) ?int.tryParse(z)];
    final zones = [for (final z in body.zones().zones) z.low];
    if (zones.join(',') != kept) await _db.putSetting(_kZones, zones.join(','));
    return zones;
  }

  /// Every routine, planned exactly as Start would plan it, for starting on the Watch with the iPhone out of reach.
  @visibleForTesting
  Future<Map<String, Object?>> buildPlan() async {
    final routines = await _ref.read(routinesProvider.future), history = await _ref.read(historyProvider.future);
    final catalog = await _ref.read(catalogProvider.future), program = await _ref.read(programProvider.future);
    final coach = await _ref.read(coachContextBuilderProvider)();
    final next = nextRoutine(routines, history.sessions.reversed.where((s) => s.routineId != null).firstOrNull?.routineId);
    final streak = _ref.read(dayStreakProvider), recentDays = recentTrainedDays(_ref.read(streakMarksProvider), _now);
    final out = <Map<String, Object?>>[];
    for (final r in routines) {
      if (r.exercises.isEmpty) continue;
      final session = await _repo.plan(name: r.routine.name, coach: coach, catalog: catalog, routine: r, program: program);
      out.add({
        'id': r.routine.id,
        'minutes': routineMinutes(r.exercises),
        ...watchSession(session, nameOf: _nameOf, gridOf: _gridOf, lastOf: _lastOf, plan: true),
      });
    }
    return {
      'v': watchProtocol,
      'next': ?next?.routine.id,
      'routines': out,
      'cardio': await _cardioPlan(),
      if (streak != null)
        'streak': {
          'days': streak.days,
          'day': dayKey(dateOnly(_now)),
          'trained': recentDays.contains(dayKey(dateOnly(_now))),
          if (streak.lastChanceDay case final d?) 'chance': dayKey(d),
          'trainedDays': recentDays,
        },
    };
  }

  /// Today's cardio, what is still open this week and an easy session, ready to start on the Watch with the phone out of reach. The heart
  /// rates are those of running: on another machine the Watch takes its `offset` off, and Run and Walk become Faster and Slower.
  Future<Map<String, Object?>> _cardioPlan() async {
    await _ref.read(cardioPlanSpecProvider.future);
    await _ref.read(importedSessionsProvider.future);
    await _ref.read(cardioSettingsProvider.future);
    final body = _ref.read(bodyZonesProvider), zones = body.of(CardioModality.outdoorRun), plan = _ref.read(cardioPlanProvider);
    final spec = _ref.read(cardioPlanSpecProvider).value, today = _ref.read(cardioTodayProvider), week = _ref.read(cardioWeekProvider(null));
    // The name of the day while it is clear which one is meant, else its date.
    String dayText(DateTime d) => d.isBefore(addDays(_ref.read(todayProvider), 7)) ? dayName(d) : dayAway(d, _ref.read(todayProvider));
    final soon = [?today.session, ...today.open, ?today.next];
    final own = spec == null ? CardioModality.values : modalityOptions(spec.questionnaire);
    Map<String, Object?> option(PlannedSession s, String id, String label, {double bias = 0}) => {
          'id': id,
          'label': label,
          'title': runTitle(convertSession(s, CardioModality.outdoorRun)),
          'machineTitle': runTitle(convertSession(s, CardioModality.bike)),
          'steps': [for (final x in runSteps(convertSession(s, CardioModality.outdoorRun), zones, bias: bias)) x.toJson()],
        };
    return {
      if (plan != null && week != null) ...{
        'title': plan.title,
        'week': {'n': week.index, 'of': week.total, 'done': week.doneCount, 'planned': week.plannedCount},
        // The whole week to look at; what of it can be started is in `sessions` under the same key.
        'days': [
          for (final s in week.sessions)
            {
              'key': s.session.key,
              'day': dayText(s.date),
              'date': dayKey(s.date),
              'title': runTitle(s.session),
              'minutes': s.session.minutes,
              if (s.done) 'done': true,
              if (s.statusOn(_ref.read(todayProvider)) == PlanStatus.skipped) 'skipped': true,
              if (s.session.isGoalEvent) 'race': true,
            },
        ],
      },
      'doneToday': today.doneToday,
      'date': dayKey(_ref.read(todayProvider)),
      'sessions': [
        // The next one too: after midnight the Watch may start it before it has heard from the phone again.
        // Then the rest of the week, which can be started from its list.
        for (final s in {?today.session, ...today.open, ?today.next, ...?week?.sessions.where((s) => s.openOn(_ref.read(todayProvider)))})
          {
            'key': s.session.key,
            'day': dayText(s.date),
            'date': dayKey(s.date),
            'machine': s.session.modality.name,
            // On a day without one it can be done now, as on the phone.
            if (s == today.next && today.canDoNext) 'early': true,
            if (_ref.read(intensityOptionsProvider(s.session.key)) case final o?) ...{
              'pick': soon.contains(s) ? o.defaultKind.name : Intensity.planned.name,
              'options': [
                for (final x in o.options)
                  // Of days further ahead only what is planned: how today feels says nothing about them, and the message stays small.
                  if ((x.kind == Intensity.planned || soon.contains(s)) && !(x.kind == Intensity.push && x.capped))
                    option(x.session, x.kind.name, switch (x.kind) { Intensity.planned => 'As planned', Intensity.optimized => 'Eased for today', Intensity.push => 'A bit more' }, bias: x.rangeBias),
              ],
            },
          },
      ],
      'easy': [for (final m in const [20, 30, 45, 60]) option(easySession(m, CardioModality.outdoorRun), '$m', '$m min')],
      'machines': [
        for (final m in CardioModality.values)
          {'id': m.name, 'label': m.label, 'activity': activityOf(m), 'indoor': m != CardioModality.outdoorRun, 'offset': body.offsetOf(m).round(), 'plan': own.contains(m), 'run': m.isRunning},
      ],
      'zones': [for (final z in zones.zones) z.low],
    };
  }

  /// The weights the Watch moves along: the ones that exist, or every multiple of the step you set for this exercise, as on the keypad.
  WeightGrid? _gridOf(String id) {
    final steps = _ref.read(exerciseStepsProvider(id)), own = steps.own;
    if (own == null || own <= 0) return _ref.read(exerciseGridProvider(id));
    final max = steps.maxLoad, top = max ?? 400;
    return WeightGrid([for (var i = 0; i * own <= top + 1e-9 && i <= 800; i++) steps.allowNegative ? -i * own : i * own, ?max], maxLoad: max);
  }

  // ---- Watch → iPhone ----

  void _onEvent(Map<String, Object?> e) {
    if (_disposed) return;
    switch (e['type']) {
      case 'status':
        final before = _ref.read(watchStatusProvider), now = WatchStatus.fromMap(e);
        _ref.read(watchStatusProvider.notifier).set(now);
        if (now.installed && !before.installed) {
          _planJson = null;
          replan();
        }
        if (now.reachable && !before.reachable) sendSoon();
      case 'inbox':
        unawaited(drain());
      case 'beat':
        unawaited(_step(() => _beat(e)));
      case 'hello':
        // The Watch app was opened: it gets everything afresh.
        _planJson = null;
        sendSoon();
        replan();
        unawaited(drain());
    }
  }

  Future<void> _beat(Map<String, Object?> e) async {
    if (e['sid'] case final String sid when CardioRun.isId(sid)) {
      if (sid != _cardioId) return;
      final at = _now;
      // First on the screen, then in the notes: this comes with every reading.
      _ref.read(cardioBeatProvider.notifier).set(CardioBeat(
            runId: sid,
            at: at,
            bpm: (e['hr'] as num?)?.round(),
            kcal: (e['kcal'] as num?)?.round() ?? 0,
            zone: (e['zone'] as num?)?.round() ?? 0,
            metres: (e['m'] as num?)?.toDouble() ?? 0,
          ));
      await _ref.read(cardioRunnerProvider).watchRecords(sid, at);
      return;
    }
    final id = await _sessionId(e['sid'] as String?);
    if (id == null || id != _activeId || _disposed) return;
    final at = _now;
    await _ref.read(watchRecordsProvider).seen(id, at);
    if (_disposed) return;
    _ref.read(watchBeatProvider.notifier).set(WatchBeat(
          sessionId: id,
          at: at,
          bpm: (e['hr'] as num?)?.round(),
          kcal: (e['kcal'] as num?)?.round() ?? 0,
          zone: (e['zone'] as num?)?.round() ?? 0,
        ));
    _beatEnd?.cancel();
    _beatEnd = Timer(WatchBeat.fresh, () => _ref.read(watchBeatProvider.notifier).set(null));
  }

  /// Carries out everything that has arrived, one at a time and in the order it was done.
  Future<void> drain() => _queue = _queue.then((_) => _step(_drain));

  Future<void> _drain() async {
    final waiting = {for (final raw in await _channel.inbox()) ?WatchCommand.fromJson(_decode(raw))}.toList()..sort((a, b) => a.seq.compareTo(b.seq));
    if (waiting.isEmpty || _disposed) return;
    await _ref.read(catalogProvider.future);
    await _ref.read(historyProvider.future);
    await _ref.read(gymEquipmentProvider.future);
    final acked = await _ackedIds(), done = <String>[];
    for (final c in waiting) {
      if (!acked.contains(c.id)) {
        try {
          // Not now: the workout on the iPhone goes first. The rest waits behind it.
          if (!await apply(c)) break;
        } catch (e, st) {
          ErrorLog.instance.recordCaught(e, st);
        }
        acked.add(c.id);
        await _db.putSetting(_kAcked, jsonEncode(acked.length > 300 ? acked.sublist(acked.length - 300) : acked));
      }
      done.add(c.id);
    }
    await _channel.ack(done);
    await send();
  }

  Object? _decode(String raw) {
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<List<String>> _ackedIds() async => ((_decode(await _db.getSetting(_kAcked) ?? '[]') as List<Object?>?) ?? const []).whereType<String>().toList();

  /// The workout a Watch-started session became here.
  Future<Map<String, Object?>> _clients() async => ((_decode(await _db.getSetting(_kClient) ?? '{}') as Map?) ?? const {}).cast<String, Object?>();
  Future<String?> _clientOf(int sessionId) async => (await _clients()).entries.where((e) => e.value == sessionId).firstOrNull?.key;
  Future<int?> _sessionId(String? sid) async => sid == null ? null : int.tryParse(sid) ?? (await _clients())[sid] as int?;

  /// Carries out one command. False: it has to wait.
  @visibleForTesting
  Future<bool> apply(WatchCommand c) async {
    if (c.op == 'setting') {
      if (c.data['saver'] is bool) await _db.putSetting(WatchSettings.kSaver, '${c.flag('saver')}');
      return true;
    }
    if (c.op == 'start') return _start(c);
    if (c.op.startsWith('cardio') || CardioRun.isId(c.text('sid') ?? '')) return _cardio(c);
    final id = await _sessionId(c.text('sid'));
    if (id == null) return true;
    if (c.op == 'recording') {
      await _ref.read(watchRecordsProvider).seen(id, c.at);
      return true;
    }
    if (c.op == 'record') {
      await _ref.read(watchRecordsProvider).arrived(id, saved: c.flag('saved'), heart: HeartRecord.fromCommand(c), recorded: recordedWorkout(c));
      return true;
    }
    final session = await _repo.loadActive();
    // Finished or thrown away on the iPhone in the meantime: there is nothing left to change.
    if (session == null || session.session.id != id) return true;
    final rest = _ref.read(restTimerProvider);
    switch (c.op) {
      case 'log':
        await _log(session, c);
      case 'edit':
        final (ex, set) = await _find(session, c);
        if (set != null) await _write(ex, set, c);
      case 'unlog':
        final (_, set) = await _find(session, c, create: false);
        if (set != null && set.completed) await _ref.read(setLoggerProvider).unlog(session, set);
      case 'addSet':
        final ex = _exercise(session, c.text('ex'));
        if (ex != null) await _repo.addSet(ex);
      case 'day':
        final only = c.text('ex');
        await _repo.useFullWeights([for (final e in session.exercises) if (only == null || e == _exercise(session, only)) e], full: c.flag('full'));
      case 'rest':
        await rest.adjust(c.integer('by') ?? 0);
      case 'skipRest':
        await rest.skip();
      case 'discard':
        await rest.stop();
        await _repo.discard(id);
      case 'finish':
        if (session.completedWorkingSets == 0) {
          await rest.stop();
          await _repo.discard(id);
        } else {
          await _ref.read(workoutFinisherProvider).finish(session, endedAt: c.at, recordedByWatch: c.flag('rec'));
          onFinishedOnWatch?.call();
        }
    }
    return true;
  }

  /// A cardio session on the Watch.
  Future<bool> _cardio(WatchCommand c) async {
    final runner = _ref.read(cardioRunnerProvider);
    if (c.op == 'cardioStart') {
      final run = CardioRun.fromJson(c.data['run']);
      if (run == null) return true;
      // An untouched workout gives way; one with sets in it is finished first.
      final lifting = await _repo.loadActive();
      if (lifting != null) {
        if (lifting.exercises.any((e) => e.sets.any((s) => s.completed))) return false;
        await _repo.discard(lifting.session.id);
      }
      await runner.startedOnWatch(run);
      return true;
    }
    final id = c.text('sid');
    if (id == null) return true;
    switch (c.op) {
      case 'cardioPause':
        await runner.pause(id, at: c.at);
      case 'cardioResume':
        await runner.resume(id, at: c.at);
      case 'cardioSkip':
        await runner.skip(id, seconds: c.integer('by'), at: c.at);
      case 'cardioDiscard':
        await runner.discard(id);
      case 'cardioFinish':
        final row = await runner.finish(id, at: c.at, byWatch: c.flag('rec'));
        if (row != null) onCardioFinishedOnWatch?.call(row);
      case 'recording':
        await runner.watchRecords(id, c.at);
      case 'record':
        await runner.watchReported(id, saved: c.flag('saved'), stats: RunStats.fromJson(c.data), recorded: recordedWorkout(c));
    }
    return true;
  }

  Future<bool> _start(WatchCommand c) async {
    final client = c.text('client') ?? c.id, clients = await _clients();
    if (clients.containsKey(client)) return true;
    // The other way round: a cardio session still running here ends now, and what was done of it is kept.
    final cardio = await _ref.read(cardioRunnerProvider).current();
    if (cardio != null) await _ref.read(cardioRunnerProvider).finish(cardio.run.id, at: c.at);
    final running = await _repo.loadActive();
    if (running != null) {
      // One workout at a time. An untouched one gives way; one with sets in it is finished first.
      if (running.exercises.any((e) => e.sets.any((s) => s.completed))) return false;
      await _repo.discard(running.session.id);
    }
    final routine = (await _ref.read(routinesProvider.future)).where((r) => r.routine.id == c.integer('routine')).firstOrNull;
    final id = await prepareWorkout(_ref.read, routine: routine, name: c.text('name'));
    _fromWatch.add(id);
    await _repo.setStartedAt(id, c.at);
    await _db.putSetting(_kClient, jsonEncode({...Map.fromEntries(clients.entries.skip(clients.length > 5 ? clients.length - 5 : 0)), client: id}));
    return true;
  }

  Future<void> _log(ActiveSession session, WatchCommand c) async {
    var (ex, set) = await _find(session, c);
    if (ex == null || set == null) return;
    if (set.completed) return _write(ex, set, c);
    await _write(ex, set, c);
    final fresh = await _repo.workoutSet(set.id) ?? set, current = await _repo.loadActive() ?? session;
    ex = current.exercises.where((e) => e.row.id == fresh.sessionExerciseId).firstOrNull ?? ex;
    final needs = _repo.needsReason(fresh, weight: fresh.weight, reps: fresh.reps, exerciseRepMin: ex.row.repMin);
    await _ref.read(setLoggerProvider).log(
          current,
          ex,
          fresh,
          rpe: fresh.isWarmup || fresh.kind == SetKind.hold ? null : (_effort(c) ?? Effort.fromRir(fresh.targetRir ?? ex.row.targetRir)).rpe,
          reason: needs ? OverrideReason.fromName(c.text('why')) ?? OverrideReason.justDidIt : null,
          at: c.at,
        );
  }

  Effort? _effort(WatchCommand c) => switch (c.integer('e')) { final e? when e >= 0 && e < Effort.values.length => Effort.values[e], _ => null };

  Future<void> _write(ActiveExercise? ex, WorkoutSet set, WatchCommand c) async {
    final weight = c.number('w'), effort = _effort(c);
    await _repo.updateSet(set.id, weight: weight, reps: c.integer('r'), rpe: effort == null || set.isWarmup ? null : () => effort.rpe);
    if (weight != null && ex != null && (weight - set.weight).abs() > 0.001) {
      final kind = _ref.read(catalogProvider).value?[ex.row.exerciseId]?.equipmentKind;
      await _repo.refreshDrops(set.id,
          increment: kind == null ? 2.5 : _ref.read(currentSettingsProvider).increments.of(kind), grid: _ref.read(exerciseGridProvider(ex.row.exerciseId)));
    }
  }

  ActiveExercise? _exercise(ActiveSession session, String? key) =>
      session.exercises.where((e) => '${e.row.id}' == key || exerciseAlias(e) == key).firstOrNull;

  /// The set a command is about, by the iPhone's id or by the name both sides know. A set that is not here (the routine changed after the
  /// Watch last heard of it) is added, so nothing done on the Watch is lost.
  Future<(ActiveExercise?, WorkoutSet?)> _find(ActiveSession session, WatchCommand c, {bool create = true}) async {
    final key = c.text('set');
    for (final e in session.exercises) {
      for (final s in e.sets) {
        if ('${s.id}' == key || setAlias(e, s) == key) return (e, s);
      }
    }
    if (!create || c.op != 'log' || key == null || int.tryParse(key) != null) return (null, null);
    var ex = _exercise(session, c.text('ex'));
    if (ex == null) {
      final info = _ref.read(catalogProvider).value?[c.text('x')];
      if (info == null) return (null, null);
      final settings = _ref.read(currentSettingsProvider);
      final added = await _repo.addExercise(
        sessionId: session.session.id,
        info: info,
        range: info.defaultRange(compound: settings.compoundRange, isolation: settings.isolationRange),
        targetSets: 1,
        restSeconds: info.isCompound ? settings.defaultRestCompound : settings.defaultRestIsolation,
        targetRir: settings.defaultRir,
        coach: await _ref.read(workoutCoachProvider)(session.session.id),
      );
      final now = await _repo.loadActive();
      ex = now?.exercises.where((e) => e.row.id == added).firstOrNull;
      return (ex, ex?.sets.firstOrNull);
    }
    await _repo.addSet(ex, warmup: c.text('kind') == SetKind.warmup.id);
    final now = await _repo.loadActive(), known = {for (final s in ex.sets) s.id};
    final after = now?.exercises.where((e) => e.row.id == ex!.row.id).firstOrNull;
    return (after, after?.sets.where((s) => !known.contains(s.id)).firstOrNull);
  }
}
