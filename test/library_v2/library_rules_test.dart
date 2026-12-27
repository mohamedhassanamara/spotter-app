// Library v2 rules: naming, muscle mapping and validation, dedupe, the strict migration match and the fallback to custom.
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/load_types.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/library/domain/v2/library_build.dart';
import 'package:spotter/features/library/domain/v2/library_dedupe.dart';
import 'package:spotter/features/library/domain/v2/library_muscles.dart';
import 'package:spotter/features/library/domain/v2/library_naming.dart';
import 'package:spotter/features/library/domain/v2/strict_match.dart';

DatasetEntry ds(String id, String name, String equipment, String target, [List<String> secondary = const [], String bodyPart = 'upper arms']) =>
    DatasetEntry(sourceId: id, mediaId: 'm$id', name: name, equipment: equipment, target: target, secondary: secondary, bodyPart: bodyPart, file: '$id-m$id');

void main() {
  group('naming: Equipment + Movement + Variant, title case', () {
    String n(String name, String equipment) => nameExercise(name, equipment).name;

    test('equipment vocabulary: lever → Machine, smith → Smith Machine, ez barbell → EZ-Bar', () {
      expect(n('lever seated hip abduction', 'leverage machine'), 'Machine Seated Hip Abduction');
      // The one exception: machine leg curls read as gyms label them.
      expect(n('lever seated leg curl', 'leverage machine'), 'Seated Leg Curl (Machine)');
      expect(n('smith bench press', 'smith machine'), 'Smith Machine Bench Press');
      expect(n('ez barbell curl', 'ez barbell'), 'EZ-Bar Curl');
      expect(n('barbell full squat', 'barbell'), 'Barbell Full Squat');
    });

    test('presentation markers are removed and kept apart (v. 2, male/female, POV)', () {
      final v2 = nameExercise('dumbbell incline bench press v. 2', 'dumbbell');
      expect(v2.name, 'Dumbbell Incline Bench Press');
      expect(v2.marker, 'v. 2');
      expect(nameExercise('push-up (male)', 'body weight').name, 'Push-Up');
    });

    test('consistent spellings: Triceps, Pull-Up, Push-Up, Romanian Deadlift', () {
      expect(n('cable tricep pushdown', 'cable'), 'Cable Triceps Pushdown');
      expect(n('pull up', 'body weight'), 'Pull-Up');
      expect(n('push up', 'body weight'), 'Push-Up');
      expect(n('barbell romanian deadlift', 'barbell'), 'Barbell Romanian Deadlift');
      expect(normalizeSpelling('Chin up'), contains('chin-up'));
    });

    test('bodyweight has no equipment word; small words stay lower case', () {
      expect(n('chest dip', 'body weight'), 'Chest Dip');
      expect(n('dumbbell bench press on floor', 'dumbbell'), isNot(contains(' On ')));
    });

    test('the label is never doubled (equipment words removed from the movement)', () {
      final named = nameExercise('lever chest press machine', 'leverage machine');
      expect(RegExp('machine', caseSensitive: false).allMatches(named.name).length, 1, reason: named.name);
    });

    test('title case helper', () {
      expect(titleCase('high-to-low cable fly'), 'High-to-Low Cable Fly');
      expect(titleCase('ez-bar jm press'), 'EZ-Bar JM Press');
    });
  });

  group('muscles: primary 1.0, secondary 0.3, keyword refinements', () {
    test('target 1.0 and secondaries 0.3', () {
      final t = mapDatasetMuscles(name: 'Barbell Curl', target: 'biceps', secondary: ['forearms']);
      expect(t.weights[Muscle.biceps], 1.0);
      expect(t.weights[Muscle.forearms], 0.3);
    });

    test('incline press → upper chest prime mover; quad-dominant squat → quads over glutes', () {
      final incline = mapDatasetMuscles(name: 'Dumbbell Incline Bench Press', target: 'pectorals', secondary: ['triceps', 'delts']);
      expect(primaryOf(incline), Muscle.upperChest);
      final squat = mapDatasetMuscles(name: 'Barbell Full Squat', target: 'glutes', secondary: ['quads', 'hamstrings'], bodyPart: 'upper legs');
      expect(primaryOf(squat), Muscle.quadriceps);
      expect(squat.weights[Muscle.glutes], greaterThan(0.3));
    });

    test('lateral raise → middle delt; reverse fly → rear delt', () {
      expect(primaryOf(mapDatasetMuscles(name: 'Dumbbell Lateral Raise', target: 'delts', secondary: [])), Muscle.middleDelt);
      expect(primaryOf(mapDatasetMuscles(name: 'Dumbbell Reverse Fly', target: 'delts', secondary: [])), Muscle.rearDelt);
    });

    test('validation: one prime mover, allowed by the movement', () {
      expect(validateMuscles('Barbell Curl', const MuscleTargets({Muscle.biceps: 1.0, Muscle.forearms: 0.3})), isEmpty);
      expect(validateMuscles('Cable Triceps Pushdown', const MuscleTargets({Muscle.lats: 1.0})), isNotEmpty, reason: 'triceps movement, lats primary');
      expect(validateMuscles('Machine Hip Adduction', const MuscleTargets({Muscle.quadriceps: 1.0})), isNotEmpty);
      expect(validateMuscles('Barbell Curl', const MuscleTargets({Muscle.biceps: 1.0, Muscle.forearms: 1.0})), isNotEmpty, reason: 'two prime movers');
      expect(validateMuscles('Barbell Curl', const MuscleTargets({Muscle.biceps: 0.3})), isNotEmpty, reason: 'no prime mover');
    });

    test('a failing entry goes to the review queue, not into the library list', () {
      final b = buildLibrary(
        dataset: [ds('0001', 'cable incline pushdown', 'cable', 'lats'), ds('0002', 'barbell curl', 'barbell', 'biceps', ['forearms'])],
        old: const [],
        mine: const [],
      );
      final bad = b.entries.firstWhere((e) => e.dataset.sourceId == '0001');
      final good = b.entries.firstWhere((e) => e.dataset.sourceId == '0002');
      expect(bad.inReview, isTrue);
      expect(bad.listed, isFalse);
      expect(good.inReview, isFalse);
      expect(good.listed, isTrue);
    });

    test('a review fix (primary muscle) or approval takes an entry out of the queue', () {
      final b = buildLibrary(
        dataset: [ds('0001', 'cable incline pushdown', 'cable', 'lats')],
        old: const [],
        mine: const [],
        overrides: const {'m0001': EntryOverride(primary: Muscle.triceps)},
      );
      expect(b.entries.single.inReview, isFalse);
      expect(primaryOf(b.entries.single.targets), Muscle.triceps);
    });

    test('hand-authored contributions for my exercises win and are kept', () {
      const hand = MuscleTargets({Muscle.lowerChest: 1.0, Muscle.upperChest: 0.6, Muscle.triceps: 0.5, Muscle.frontDelt: 0.4});
      final b = buildLibrary(
        dataset: [ds('0025', 'barbell bench press', 'barbell', 'pectorals', ['triceps', 'delts'], 'chest')],
        old: const [OldExercise(id: 'Barbell_Bench_Press_-_Medium_Grip', name: 'Barbell Bench Press - Medium Grip', equipment: 'barbell')],
        mine: const ['Barbell_Bench_Press_-_Medium_Grip'],
        handAuthored: const {'Barbell_Bench_Press_-_Medium_Grip': hand},
      );
      final e = b.entries.single;
      expect(e.id, 'Barbell_Bench_Press_-_Medium_Grip', reason: 'my exercise keeps its id');
      expect(e.targets.weights, hand.weights);
      expect(e.handAuthored, isTrue);
    });

    test('load type and how to log follow the equipment', () {
      expect(loadTypeFor(gear: 'Barbell', name: 'Barbell Curl', datasetEquipment: 'barbell'), LoadType.barbell);
      expect(loadTypeFor(gear: 'Smith Machine', name: 'Smith Machine Squat', datasetEquipment: 'smith machine'), LoadType.plateBothSides);
      expect(loadTypeFor(gear: 'Machine', name: 'Machine Seated Leg Curl', datasetEquipment: 'leverage machine'), LoadType.stack);
      expect(loadTypeFor(gear: 'Sled', name: 'Sled 45° Leg Press', datasetEquipment: 'sled machine'), LoadType.plateBothSides);
      expect(loadTypeFor(gear: 'Cable', name: 'Cable Triceps Pushdown', datasetEquipment: 'cable'), LoadType.stack);
      expect(loadTypeFor(gear: 'Dumbbell', name: 'Dumbbell Curl', datasetEquipment: 'dumbbell'), LoadType.dumbbell);
      expect(loadTypeFor(gear: '', name: 'Pull-Up', datasetEquipment: 'body weight'), LoadType.bodyweight);
    });
  });

  group('dedupe: movement + equipment + meaningful variant', () {
    DedupeItem item(String id, String name, String eq) => DedupeItem(sourceId: id, named: nameExercise(name, eq));

    test('true duplicates merge (plain entry kept), real variants stay apart', () {
      final clusters = dedupe([
        item('0003', 'dumbbell incline bench press v. 2', 'dumbbell'),
        item('0002', 'dumbbell incline bench press', 'dumbbell'),
        item('0004', 'dumbbell decline bench press', 'dumbbell'),
        item('0005', 'barbell incline bench press', 'barbell'),
        item('0006', 'push-up (male)', 'body weight'),
        item('0007', 'push up', 'body weight'),
      ]);
      final incline = clusters.firstWhere((c) => c.items.any((i) => i.sourceId == '0002'));
      expect(incline.keeper.sourceId, '0002', reason: 'plain beats v. 2');
      expect(incline.merged.map((i) => i.sourceId), ['0003']);
      expect(clusters.firstWhere((c) => c.keeper.sourceId == '0004').items, hasLength(1), reason: 'decline is a variant');
      expect(clusters.firstWhere((c) => c.keeper.sourceId == '0005').items, hasLength(1), reason: 'other equipment');
      final pushUp = clusters.firstWhere((c) => c.items.any((i) => i.sourceId == '0007'));
      expect(pushUp.keeper.sourceId, '0007');
      expect(pushUp.items, hasLength(2));
    });

    test('merged names become aliases of the kept entry', () {
      final b = buildLibrary(
        dataset: [ds('0002', 'dumbbell incline bench press', 'dumbbell', 'pectorals'), ds('0003', 'dumbbell incline bench press v. 2', 'dumbbell', 'pectorals')],
        old: const [],
        mine: const [],
      );
      expect(b.entries, hasLength(1));
      expect(b.entries.single.aliases, contains('dumbbell incline bench press v. 2'));
      expect(b.entries.single.merged.single.sourceId, '0003');
    });
  });

  group('migration matching: same movement AND same equipment, else custom', () {
    final targets = [
      const MatchTarget(id: 'a', name: 'Dumbbell Incline Bench Press', gear: 'Dumbbell', aliases: ['dumbbell incline press']),
      const MatchTarget(id: 'b', name: 'Barbell Incline Bench Press', gear: 'Barbell'),
      const MatchTarget(id: 'c', name: 'Dumbbell Preacher Curl', gear: 'Dumbbell'),
      const MatchTarget(id: 'd', name: 'Seated Leg Curl (Machine)', gear: 'Machine'),
      const MatchTarget(id: 'e', name: 'Cable Triceps Pushdown', gear: 'Cable'),
    ];
    final m = StrictMatcher(targets);

    test('exact → alias → fuzzy', () {
      expect(m.match(name: 'Dumbbell Incline Bench Press', equipment: 'dumbbell')!.method, MatchMethod.exact);
      expect(m.match(name: 'Dumbbell Incline Press', equipment: 'dumbbell')!.method, MatchMethod.alias);
      final fuzzy = m.match(name: 'Incline Dumbbell Bench Press', equipment: 'dumbbell');
      expect(fuzzy?.target.id, 'a');
      expect(fuzzy?.method, MatchMethod.fuzzy);
      expect(m.match(name: 'Cable Tricep Pushdown', equipment: 'cable')?.target.id, 'e', reason: 'spelling normalised');
    });

    test('other equipment never matches', () {
      expect(m.match(name: 'Smith Machine Incline Bench Press', equipment: 'machine'), isNull);
      expect(m.match(name: 'Dumbbell Triceps Pushdown', equipment: 'dumbbell'), isNull);
    });

    test('another variant never matches (hammer, seated, single-arm)', () {
      expect(m.match(name: 'Dumbbell Preacher Hammer Curl', equipment: 'dumbbell'), isNull);
      expect(m.match(name: 'Lying Leg Curls', equipment: 'machine'), isNull, reason: 'lying ≠ seated');
      expect(m.match(name: 'One Arm Dumbbell Preacher Curl', equipment: 'dumbbell'), isNull);
    });

    test('no match → no id map entry: the exercise stays (or becomes) custom', () {
      final b = buildLibrary(
        dataset: [ds('0010', 'dumbbell preacher curl', 'dumbbell', 'biceps')],
        old: const [
          OldExercise(id: 'Preacher_Hammer_Dumbbell_Curl', name: 'Preacher Hammer Dumbbell Curl', equipment: 'dumbbell'),
          OldExercise(id: 'Dumbbell_Preacher_Curl_old', name: 'Dumbbell Preacher Curl', equipment: 'dumbbell'),
          OldExercise(id: 'custom_1', name: 'Landmine Rotation Press', equipment: 'barbell', isCustom: true),
        ],
        mine: const ['Preacher_Hammer_Dumbbell_Curl', 'custom_1'],
      );
      expect(b.idMap.containsKey('Preacher_Hammer_Dumbbell_Curl'), isFalse);
      expect(b.idMap.containsKey('custom_1'), isFalse);
      expect(b.idMap['Dumbbell_Preacher_Curl_old'], b.entries.single.id);
    });

    test('a pin decides: media or custom', () {
      final b = buildLibrary(
        dataset: [ds('0010', 'dumbbell preacher curl', 'dumbbell', 'biceps'), ds('0011', 'dumbbell zottman preacher curl', 'dumbbell', 'biceps')],
        old: const [
          OldExercise(id: 'One_Arm_Dumbbell_Preacher_Curl', name: 'One Arm Dumbbell Preacher Curl', equipment: 'dumbbell'),
          OldExercise(id: 'DB_Preacher', name: 'Preacher Curl (DB)', equipment: 'dumbbell'),
        ],
        mine: const ['One_Arm_Dumbbell_Preacher_Curl', 'DB_Preacher'],
        pins: const {'One_Arm_Dumbbell_Preacher_Curl': Pin(custom: true), 'DB_Preacher': Pin(media: 'm0010')},
      );
      expect(b.idMap.containsKey('One_Arm_Dumbbell_Preacher_Curl'), isFalse);
      expect(b.entries.firstWhere((e) => e.dataset.mediaId == 'm0010').id, 'DB_Preacher', reason: 'adopted: keeps my id');
    });
  });
}
