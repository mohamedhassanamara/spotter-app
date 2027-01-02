import '../../../core/domain/gym.dart';
import '../../../core/domain/training.dart';
import '../../../core/db/database.dart';
import '../../coach/domain/guardrail.dart';
import '../../workout/data/session_repository.dart';
import '../../workout/domain/lighter_switch.dart';
import '../../workout/domain/rest_rules.dart';
import '../../workout/domain/set_kinds.dart';
import '../../workout/domain/superset_rounds.dart';

/// What the phone and the watch say to each other (ios/SpotterWatchApp/Core and android/wear/…/core read and write the same; docs/WATCH.md).
///
/// The iPhone owns the workout. It sends its state; the Watch shows it, applies what is done on the wrist to its own copy at once, and sends
/// the same thing back as a command. A command stays queued on the Watch until the iPhone names it in `acked`.
const watchProtocol = 1;

/// How the last session ended (lifting or cardio), as the watch is told: a setting, so it hears of it however late it comes back.
const watchLastKey = 'watch_last';

/// The name of a set that both sides can work out before they have talked: the routine row, the kind of set and which one it is
/// ("r12:s2"). A workout started on the Watch without the iPhone uses these until the iPhone's own ids arrive.
String setAlias(ActiveExercise e, WorkoutSet s) {
  final kind = s.kind;
  final n = e.sets.where((x) => x.kind == kind && (x.position < s.position || x.id == s.id)).length;
  return '${exerciseAlias(e)}:${_letter(kind)}$n';
}

String exerciseAlias(ActiveExercise e) => e.row.routineExerciseId == null ? 'x${e.row.id}' : 'r${e.row.routineExerciseId}';

String _letter(SetKind k) => switch (k) {
      SetKind.warmup => 'w',
      SetKind.working => 's',
      SetKind.drop => 'd',
      SetKind.myo => 'm',
      SetKind.hold => 'h',
    };

double _q(double v) => (v * 1000).roundToDouble() / 1000;

/// The session as the Watch needs it. With [plan], it is a routine that has not been started: names only, no ids.
Map<String, Object?> watchSession(
  ActiveSession session, {
  required String Function(ActiveExercise) nameOf,
  required WeightGrid? Function(String exerciseId) gridOf,
  required List<LoggedSet> Function(String exerciseId) lastOf,
  bool plan = false,
}) {
  return {
    'name': session.session.name,
    if (!plan) ...{'sid': '${session.session.id}', 'startedAt': session.session.startedAt.millisecondsSinceEpoch},
    'exercises': [
      for (final e in session.exercises)
        {
          'k': plan ? exerciseAlias(e) : '${e.row.id}',
          'a': exerciseAlias(e),
          'x': e.row.exerciseId,
          'n': nameOf(e),
          if (e.row.supersetGroup != null) 'ss': '${e.row.supersetGroup}',
          if ((e.suggestion?.headline ?? '').isNotEmpty) 'tip': e.suggestion!.headline,
          'grid': _grid(gridOf(e.row.exerciseId), e),
          'last': [for (final s in lastOf(e.row.exerciseId).take(8)) {'w': _q(s.weight), 'r': s.reps}],
          // A Yellow or Red day: which of its two plans the open sets follow.
          if (LighterSwitch.of(e) case final l? when l.canSwitch) 'day': l.isFull ? 'full' : 'lighter',
          'sets': [for (final s in e.sets) _set(session, e, s, plan, LighterSwitch.of(e)?.others[s.id])],
        },
    ],
    // The order sets are done in, supersets alternating.
    'order': [for (final s in supersetOrder(session.exercises)) plan ? _aliasOf(session, s) : '${s.id}'],
  };
}

String _aliasOf(ActiveSession session, WorkoutSet s) => setAlias(session.exercises.firstWhere((e) => e.row.id == s.sessionExerciseId), s);

/// The loads that exist, up to well past what the exercise needs today.
List<double> _grid(WeightGrid? grid, ActiveExercise e) {
  if (grid == null) return const [];
  final top = e.sets.fold<double>(0, (m, s) => s.weight.abs() > m ? s.weight.abs() : m);
  final cap = top * 2 < 60 ? 60.0 : top * 2;
  return [for (final v in grid.values) if (v.abs() <= cap) _q(v)];
}

/// The rest after [s] once the lighter plan's drop under it is gone.
int _restAlone(ActiveSession session, ActiveExercise e, WorkoutSet s) {
  final i = e.sets.indexWhere((x) => x.id == s.id);
  final sets = [for (final (j, x) in e.sets.indexed) if (j != i + 1 || !isLighterFollowUp(x)) x];
  return restAfterSet(session, ActiveExercise(row: e.row, sets: sets, suggestion: e.suggestion), s, assumeRound: true) ?? 0;
}

Map<String, Object?> _set(ActiveSession session, ActiveExercise e, WorkoutSet s, bool plan, OtherSet? other) {
  // On a lighter day, last time's weight is no override either.
  final kind = s.kind, full = s.fullWeight, suggested = s.suggestedWeight == null || full == null || full < s.suggestedWeight! ? s.suggestedWeight : full;
  final rated = kind != SetKind.warmup && kind != SetKind.hold;
  final effort = rated ? (Effort.fromRpe(s.rpe) ?? Effort.fromRir(s.targetRir ?? e.row.targetRir)) : null;
  final judged = suggested != null && kind == SetKind.working;
  return {
    'k': plan ? setAlias(e, s) : '${s.id}',
    'a': setAlias(e, s),
    'kind': kind.id,
    'w': _q(s.weight),
    'r': s.reps,
    if (kind == SetKind.working) ...{'min': s.targetRepMin ?? e.row.repMin, 'max': s.targetRepMax ?? e.row.repMax},
    if (effort != null) 'e': effort.index,
    'rest': restAfterSet(session, e, s, assumeRound: true) ?? 0,
    // The same set in the day's other plan, so the Watch can switch on its own.
    if (other != null) 'alt': {'w': _q(other.weight), 'r': other.reps, 'e': Effort.fromRir(other.rir).index, if (other.full == null) 'rest': _restAlone(session, e, s)},
    // The lighter plan's drop (1), or the second half of a split set (2).
    if (isLighterFollowUp(s)) 'half': s.technique == lighterSplitTechnique ? 2 : 1,
    if (s.completed) ...{'done': true, 'at': s.completedAt?.millisecondsSinceEpoch},
    // Too heavy and short of the range asks why, as on the phone (Guardrail).
    if (judged) ...{'over': suggested <= 0 ? 0.0 : _q(suggested * (1 + Guardrail.overrideTolerance)), 'short': (s.targetRepMin ?? e.row.repMin) - LoggedSet.egoRepSlack},
  };
}

/// Something done on the Watch.
class WatchCommand {
  const WatchCommand({required this.id, required this.seq, required this.op, required this.at, required this.data});

  final String id;
  final int seq;

  /// start, log, unlog, edit, addSet, day (the lighter plan or last time's weights), rest, skipRest, finish, discard, recording, record, setting;
  /// cardioStart, cardioPause, cardioResume, cardioSkip, cardioFinish, cardioDiscard
  final String op;
  final DateTime at;
  final Map<String, Object?> data;

  String? text(String key) => data[key] as String?;
  double? number(String key) => (data[key] as num?)?.toDouble();
  int? integer(String key) => (data[key] as num?)?.round();
  bool flag(String key) => data[key] == true;

  static WatchCommand? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final m = raw.cast<String, Object?>();
    final id = m['id'], op = m['op'], at = m['at'];
    if (id is! String || op is! String || at is! num) return null;
    return WatchCommand(id: id, seq: (m['seq'] as num?)?.round() ?? 0, op: op, at: DateTime.fromMillisecondsSinceEpoch(at.round()), data: m);
  }
}

/// What the Watch measured during a workout: kept with the session for its graph (the full samples are in Apple Health).
class HeartRecord {
  const HeartRecord({required this.average, required this.max, required this.kcal, required this.points, required this.zoneSeconds, this.seconds = 0});

  final int average;
  final int max;
  final int kcal;

  /// Heart rate at even steps from start to end; 0 where there was no reading.
  final List<int> points;

  /// Seconds in zones 1–5 (below zone 1 is not counted).
  final List<int> zoneSeconds;
  final int seconds;

  static const maxPoints = 90;
  static String key(int sessionId) => 'heart:$sessionId';

  String encode() => '1|$average|$max|$kcal|$seconds|${zoneSeconds.join(',')}|${points.join(',')}';

  static HeartRecord? decode(String? raw) {
    final p = raw?.split('|');
    if (p == null || p.length != 7 || p[0] != '1') return null;
    List<int> list(String s) => [for (final x in s.split(',')) ?int.tryParse(x)];
    return HeartRecord(
      average: int.tryParse(p[1]) ?? 0,
      max: int.tryParse(p[2]) ?? 0,
      kcal: int.tryParse(p[3]) ?? 0,
      seconds: int.tryParse(p[4]) ?? 0,
      zoneSeconds: list(p[5]),
      points: list(p[6]),
    );
  }

  static HeartRecord? fromCommand(WatchCommand c) {
    List<int> list(String key) => [for (final x in (c.data[key] as List<Object?>? ?? const [])) if (x is num) x.round()];
    final points = list('hr');
    final average = c.integer('avg') ?? 0, kcal = c.integer('kcal') ?? 0;
    if (points.isEmpty && average == 0 && kcal == 0) return null;
    return HeartRecord(average: average, max: c.integer('max') ?? 0, kcal: kcal, points: points.take(maxPoints).toList(), zoneSeconds: list('zones'), seconds: c.integer('secs') ?? 0);
  }
}

/// What a Wear OS watch recorded, as Health Connect gets it from this phone. Null from an Apple Watch, which saves its workouts itself.
Map<String, Object?>? recordedWorkout(WatchCommand c) {
  final first = c.integer('beatsFrom'), flat = [for (final x in (c.data['beats'] as List<Object?>? ?? const [])) if (x is num) x.round()];
  final parts = [for (final p in (c.data['parts'] as List<Object?>? ?? const [])) if (p is Map) p.cast<String, Object?>()];
  if (c.data['beats'] == null) return null;
  final beats = <List<int>>[];
  // Seconds since the reading before, then beats per minute.
  for (var i = 0, at = first ?? 0; first != null && i + 1 < flat.length; i += 2) {
    at += flat[i] * 1000;
    beats.add([at, flat[i + 1]]);
  }
  return {'kcal': c.integer('kcal') ?? 0, 'beats': beats, 'parts': parts};
}

/// The heart rate as it is now, while the Watch records.
class WatchBeat {
  const WatchBeat({required this.sessionId, required this.at, this.bpm, this.kcal = 0, this.zone = 0});
  final int sessionId;
  final DateTime at;
  final int? bpm;
  final int kcal;
  final int zone;

  static const fresh = Duration(seconds: 75);
}
