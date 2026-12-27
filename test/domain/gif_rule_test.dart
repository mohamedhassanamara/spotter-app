// The strict GIF rule (same movement and same equipment, otherwise no GIF), checked against library v2's dataset entries
// (assets/library/library.json: the ExerciseDB media the app shows) and its hand decisions (tool/library/pins.json).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/tutorials/domain/gif_rule.dart';
import 'package:spotter/features/tutorials/domain/media_matcher.dart';

import '../support/v2_catalog.dart';

/// Pins whose GIF the rule's word check refuses although it is the same movement on the same equipment: reviewed synonyms
/// (and one dataset typo). Any other pin must pass the rule or record its GIF check in its reason.
const _reviewedSynonyms = {
  'Wide-Grip_Lat_Pulldown': 'cable bar lateral pulldown = wide-grip bar pulldown',
  'Cable_Rear_Delt_Fly': 'rear delt fly = reverse fly',
  'Preacher_Hammer_Dumbbell_Curl': 'the dataset spells preacher "peacher"',
  'Cable_One_Arm_Tricep_Extension': 'logged as Single Arm Tricep Pushdown: it is the pushdown',
};

void main() {
  final library = libraryEntries;
  EdbExercise toEdb(Map<String, dynamic> e) => datasetEdb(e);
  final edb = [for (final e in library) toEdb(e)];
  final matcher = MediaMatcher(edb);
  // A dataset GIF by any of its names (dataset name, v2 name, merged names, aliases).
  EdbExercise gif(String name) {
    final n = name.toLowerCase();
    final e = library.firstWhere(
      (e) => [e['source_name'], e['name'], ...(e['aliases'] as List? ?? const []), ...[for (final m in (e['merged'] as List? ?? const [])) (m as Map)['name']]]
          .any((x) => (x as String).toLowerCase() == n),
      orElse: () => fail('no GIF named $name'),
    );
    return toEdb(e);
  }

  GifVerdict verdict(String name, String? equipment, String gifName) => gifVerdict(name: name, equipment: equipment, edb: gif(gifName), matcher: matcher);

  group('strict GIF rule: same movement and same equipment, otherwise no GIF', () {
    test('the mismatches found in my routines are refused', () {
      expect(verdict('Dumbbell Walking Lunge', 'dumbbell', 'dumbbell lunge'), GifVerdict.wrongMovement, reason: 'walking vs standing');
      expect(verdict('Dumbbell Walking Lunge', 'dumbbell', 'walking lunge'), GifVerdict.wrongEquipment, reason: 'bodyweight demo');
      expect(verdict('Crunches', 'body only', 'reverse crunch'), GifVerdict.wrongMovement);
      expect(verdict('EZ-Bar Skullcrusher', 'e-z curl bar', 'ez barbell curl'), GifVerdict.wrongMovement, reason: 'a curl is not a skull crusher');
      expect(verdict('T-Bar Row with Handle', 'barbell', 'lever t bar row'), GifVerdict.wrongEquipment);
      expect(verdict('Pendulum Squat', 'machine', 'smith squat'), GifVerdict.wrongMovement);
      expect(verdict('Single-Leg Leg Extension', 'machine', 'lever leg extension'), GifVerdict.wrongMovement, reason: 'one leg vs two');
      expect(verdict('Side Lunge', 'body only', 'lunge with jump'), GifVerdict.wrongMovement);
    });

    test('the same movement on the same equipment passes, whatever the wording', () {
      expect(verdict('Crunches', 'body only', 'crunch floor'), GifVerdict.ok);
      expect(verdict('Butterfly', 'machine', 'lever seated fly'), GifVerdict.ok, reason: 'pec deck / butterfly');
      expect(verdict('Leverage Iso Row', 'machine', 'lever seated row'), GifVerdict.ok);
      expect(verdict('Side Lateral Raise', 'dumbbell', 'dumbbell lateral raise'), GifVerdict.ok, reason: '"side" is part of the name of a lateral raise');
    });

    test('the matcher never offers a candidate that breaks the rule', () {
      final r = matcher.match(const LibraryExerciseKey(id: 'x', name: 'Dumbbell Walking Lunge', equipment: 'dumbbell', primaryMuscles: ['quadriceps']));
      expect(r.candidates, isEmpty);
      final e = matcher.match(const LibraryExerciseKey(id: 'y', name: 'EZ-Bar Skullcrusher', equipment: 'e-z curl bar', primaryMuscles: ['triceps']));
      expect(e.candidates.where((c) => c.edb.name.toLowerCase().contains('curl')), isEmpty);
    });

    test('every GIF pinned to one of my exercises obeys the rule, or records the GIF check that overrides it', () {
      final pins = (jsonDecode(File('tool/library/pins.json').readAsStringSync()) as Map<String, dynamic>)['pins'] as Map<String, dynamic>;
      final failures = <String>[];
      for (final e in library.where((e) => e['mine'] == true && pins[e['id']] is Map && (pins[e['id']] as Map)['media'] != null)) {
        final reason = (pins[e['id']] as Map)['reason'] as String? ?? '';
        final mine = ((e['aliases'] as List?)?.firstOrNull ?? e['name']) as String; // my old name; equipment stays mine for my exercises
        final v = gifVerdict(name: mine, equipment: e['equipment'] as String?, edb: toEdb(e), matcher: matcher);
        if (v != GifVerdict.ok && !reason.contains('GIF checked') && !_reviewedSynonyms.containsKey(e['id'])) failures.add('$mine → ${e['source_name']}: $v ($reason)');
      }
      expect(failures, isEmpty);
    });
  });
}
