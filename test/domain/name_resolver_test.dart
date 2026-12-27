import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/library/domain/name_resolver.dart';

import '../support/library_ids.dart';
import '../support/v2_catalog.dart';

void main() {
  loadLibraryMeta();
  final r = ExerciseNameResolver(v2Catalog().values);

  test('exact names win', () {
    expect(r.resolve('Smith Machine Bench Press')!.exercise.id, 'Smith_Machine_Bench_Press');
    expect(r.resolve('Pendulum Squat')!.exercise.id, 'sp_pendulum_squat');
    expect(r.resolve('face pull')!.score, 1);
  });

  test('an old name (library alias) resolves exactly to the exercise that now carries the dataset name', () {
    expect(r.resolve('Face Pull')!.exercise.id, 'Face_Pull');
    expect(r.resolve('Leverage Chest Press')!.exercise.id, 'Leverage_Chest_Press');
    expect(r.resolve('Butterfly')!.exercise.id, 'Butterfly');
  });

  test('program substitution names resolve to sensible library exercises', () {
    expect(r.resolve('DB Bench Press')!.exercise.id, 'Dumbbell_Bench_Press');
    expect(r.resolve('Lying Leg Curl')!.exercise.id, 'Lying_Leg_Curls');
    expect(r.resolve('Leg Press')!.exercise.id, v2('Leg_Press'));
  });

  test('a substitution chosen from the Replace list counts as one, also when the library names it differently', () {
    final catalog = v2Catalog();
    final fly = r.resolve('DB Flye')!.exercise;
    expect(fly.name, isNot('DB Flye'));
    expect(isOneOf(['Cable Crossover', 'DB Flye'], fly, catalog: catalog.values), isTrue);
    expect(isOneOf(['DB Flye'], catalog['Face_Pull']!, catalog: catalog.values), isFalse);
    expect(isOneOf(const [], fly, catalog: catalog.values), isFalse);
  });

  test('nonsense does not resolve', () {
    expect(r.resolve('Underwater basket weaving'), isNull);
  });
}
