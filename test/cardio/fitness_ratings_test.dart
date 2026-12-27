import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/fitness_ratings.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

void main() {
  test('VO2 max rating from the percentile', () {
    expect(vo2Rating(97).label, 'Superior');
    expect(vo2Rating(85).label, 'Excellent');
    expect(vo2Rating(65).label, 'Above average');
    expect(vo2Rating(50).label, 'Average');
    expect(vo2Rating(30).label, 'Below average');
    expect(vo2Rating(10).label, 'Low');
    expect(vo2Rating(65).sentence, 'Above average for your age');
  });

  test('resting heart rate by age and sex (YMCA bands): lower is better', () {
    expect(restingHrRating(52, age: 22, sex: BiologicalSex.male).label, 'Athlete level');
    expect(restingHrRating(60, age: 22, sex: BiologicalSex.male).label, 'Excellent');
    expect(restingHrRating(68, age: 30, sex: BiologicalSex.male).label, 'Above average');
    expect(restingHrRating(72, age: 40, sex: BiologicalSex.male).label, 'Average');
    expect(restingHrRating(90, age: 40, sex: BiologicalSex.male).label, 'Poor');
    expect(restingHrRating(66, age: 30, sex: BiologicalSex.female).label, 'Good');
    expect(restingHrRating(66, age: 30, sex: BiologicalSex.female).sentence, 'Good for your age');
    expect(restingHrRating(90, age: 70, sex: BiologicalSex.female).good, isFalse);
  });

  test('resting heart rate without age or sex is a general range, not an age rating', () {
    final r = restingHrRating(55);
    expect(r.forAge, isFalse);
    expect(r.sentence, isNot(contains('for your age')));
    expect(restingHrRating(110).good, isFalse);
  });

  test('HRV is a general reference; heart-rate recovery: 12 or less is below the healthy range (Cole 1999)', () {
    expect(hrvRating(15).good, isFalse);
    expect(hrvRating(50).label, 'Typical');
    expect(hrvRating(50).forAge, isFalse);
    expect(hrRecoveryRating(12).label, 'Below the healthy range');
    expect(hrRecoveryRating(20).label, 'Typical');
    expect(hrRecoveryRating(30).label, 'Good');
    expect(hrRecoveryRating(45).label, 'Excellent');
  });
}
