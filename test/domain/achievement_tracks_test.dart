import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/gamification/domain/achievement_tracks.dart';
import 'package:spotter/features/gamification/domain/achievements.dart';

void main() {
  AchievementDef def(String key, AchievementType type, num threshold) =>
      AchievementDef(key: key, title: key, description: key, icon: 'trophy', type: type, threshold: threshold.toDouble(), category: AchievementCategory.consistency);
  final at = DateTime(2026, 12);

  test('steps on the same metric are one achievement, lowest first', () {
    final t = buildTracks([
      TrackStep(def('b', AchievementType.sessions, 25), at, 1),
      TrackStep(def('s', AchievementType.streakDays, 7), null, 0.4),
      TrackStep(def('c', AchievementType.sessions, 100), null, 0.3),
      TrackStep(def('a', AchievementType.sessions, 1), at, 1),
    ]);
    expect(t.map((x) => x.id), ['sessions', 'streakDays']);
    expect(t.first.steps.map((s) => s.def.key), ['a', 'b', 'c']);
    expect((t.first.stage, t.first.current!.def.key, t.first.next!.def.key, t.first.complete), (2, 'b', 'c', false));
    expect((t.last.stage, t.last.started, t.last.current, t.last.next!.def.key), (0, false, null, 's'));
  });

  test('a higher step held on its own counts for the ones under it; the top has no next', () {
    final t = buildTracks([TrackStep(def('a', AchievementType.prs, 1), null, 1), TrackStep(def('b', AchievementType.prs, 10), at, 1)]).single;
    expect((t.stage, t.complete, t.next), (2, true, null));
  });

  test('every metric has a name of its own', () {
    final names = AchievementType.values.map(trackName);
    expect(names.toSet().length, AchievementType.values.length);
    expect(names.every((n) => n.isNotEmpty), isTrue);
  });
}
