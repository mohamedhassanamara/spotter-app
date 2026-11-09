import 'dart:convert';

import '../../cardio/data/cardio_health_source.dart';
import '../../cardio/domain/modality.dart';
import '../../cardio/domain/schedule.dart';
import '../../cardio/domain/workout_match.dart';

/// A Health workout that has been tied to a Spotter workout (strength session or cardio session).
class HealthLink {
  const HealthLink({required this.kind, required this.id});

  /// strength | cardio
  final String kind;
  final int id;
}

/// Which Health workouts (by their HKWorkout UUID) belong to which Spotter workout. A Health workout is linked once, never duplicated.
class HealthLinks {
  HealthLinks([Map<String, HealthLink> links = const {}]) : _links = {...links};
  final Map<String, HealthLink> _links;

  bool isLinked(String hkUuid) => _links.containsKey(hkUuid);
  HealthLink? of(String hkUuid) => _links[hkUuid];
  Iterable<String> get uuids => _links.keys;

  /// Links [hkUuid]; false (and nothing changes) when it already is. Linking again to the same workout is fine and reports false too.
  bool link(String hkUuid, HealthLink l) {
    if (_links.containsKey(hkUuid)) return false;
    _links[hkUuid] = l;
    return true;
  }

  String encode() => jsonEncode({for (final e in _links.entries) e.key: {'k': e.value.kind, 'id': e.value.id}});

  static HealthLinks decode(String? s) {
    if (s == null || s.isEmpty) return HealthLinks();
    try {
      final j = jsonDecode(s) as Map<String, Object?>;
      return HealthLinks({for (final e in j.entries) e.key: HealthLink(kind: (e.value! as Map)['k'] as String, id: ((e.value! as Map)['id'] as num).toInt())});
    } catch (_) {
      return HealthLinks();
    }
  }
}

/// Health workouts of the last [days] days that are not linked to a Spotter workout, newest first. Left out: workouts Spotter wrote itself
/// ([ownSources], so the Strength workouts it saved to Health do not come back as duplicates), ones already linked, and ones the person hid.
List<HealthWorkout> unlinkedWorkouts(
  List<HealthWorkout> all,
  HealthLinks links, {
  required DateTime now,
  int days = 14,
  Set<String> ownSources = const {},
  Set<String> hidden = const {},
  Set<String> alsoLinked = const {},
}) {
  final from = now.subtract(Duration(days: days));
  return [
    for (final w in all)
      if (!w.start.isBefore(from) &&
          !w.start.isAfter(now) &&
          !links.isLinked(w.id) &&
          !alsoLinked.contains(w.id) &&
          !hidden.contains(w.id) &&
          !ownSources.contains(w.source) &&
          w.minutes >= 1)
        w,
  ]..sort((a, b) => b.start.compareTo(a.start));
}

/// The planned session a Health cardio workout fulfils: the one scheduled on the workout's day, not done yet, whose machine fits the workout's
/// type ("other" fits any). Null when none does (then the import makes a free session).
ScheduledSession? matchPlanned(HealthWorkout w, List<ScheduledSession> scheduled) {
  if (!w.isCardio) return null;
  final day = DateTime(w.start.year, w.start.month, w.start.day);
  for (final s in scheduled) {
    if (s.done || s.date != day) continue;
    if (acceptedWorkoutTypes(s.session.modality).contains(w.type) || w.type == 'other') return s;
  }
  return null;
}

/// The machine a Health workout type stands for (running → treadmill unless it was outdoors).
CardioModality modalityOf(HealthWorkout w, {CardioModality fallback = CardioModality.treadmill}) => switch (w.type) {
      'running' || 'walking' || 'hiking' => CardioModality.outdoorRun,
      'cycling' => CardioModality.bike,
      'elliptical' => CardioModality.elliptical,
      'stairs' => CardioModality.stairMachine,
      _ => fallback,
    };
