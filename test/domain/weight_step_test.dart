import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/load_types.dart';
import 'package:spotter/core/domain/weight_step.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/workout/presentation/keypad.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('defaults by equipment come from the one table', () {
    expect(defaultStepFor(equipment: 'barbell'), 2.5);
    expect(defaultStepFor(equipment: 'e-z curl bar'), 2.5);
    expect(defaultStepFor(equipment: 'dumbbell'), 2);
    expect(defaultStepFor(equipment: 'machine', name: 'Seated Row'), 5);
    expect(defaultStepFor(equipment: 'machine', name: 'Plate Loaded Chest Press'), 5);
    expect(defaultStepFor(equipment: 'cable'), 2.5);
    expect(defaultStepFor(equipment: 'machine', name: 'Smith Machine Squat'), 2.5);
    expect(defaultStepFor(equipment: 'dumbbell', name: 'X', isCustom: true), 2.5, reason: 'custom exercises');
    expect(defaultStepFor(equipment: null), 2.5);
  });

  test('labels: no trailing zeros, kg and lb', () {
    expect(stepLabel(2, -1), '−2');
    expect(stepLabel(2, 1), '+2');
    expect(stepLabel(1.25, 1), '+1.25');
    expect(stepLabel(0.5, -1), '−0.5');
    expect(stepLabel(2.5, 1), '+2.5');
    expect(stepLabel(10, 1), '+10');
    expect(stepLabel(2.5, 1, unit: WeightUnit.lb), '+5.51');
    expect(stepLabel(5, -1, unit: WeightUnit.lb), '−11.02');
  });

  test('stepping rounds: floats never show noise', () {
    var w = 0.0;
    for (var i = 0; i < 3; i++) {
      w = stepWeight(w, 1, 0.1);
    }
    expect(w, 0.3, reason: '0.1 + 0.1 + 0.1 is 0.30000000000000004 in floats');
    expect(KeypadBuffer.formatPlain(w), '0.3');
    expect(stepWeight(22.5, -1, 2.5), 20);
    expect(stepWeight(1, -1, 2.5), 0, reason: 'never below 0');
    expect(stepWeight(-10, -1, 2.5, allowNegative: true), -12.5, reason: 'assisted');
    expect(stepWeight(48, 1, 5, cap: 50), 50, reason: 'max load');
  });

  test('keypad buffer follows the steps it is given (the label and the move are the same number)', () {
    final b = KeypadBuffer(field: KeypadField.kg)..set(20);
    b.step(1, steps: const WeightSteps(own: 1.25), fallback: 0);
    expect(b.text, '21.25');
    b.step(-1, steps: const WeightSteps(own: 2), fallback: 0);
    expect(b.text, '19.25');
    final c = KeypadBuffer(field: KeypadField.kg)..set(0.2);
    c.step(1, steps: const WeightSteps(own: 0.1), fallback: 0);
    expect(c.text, '0.3');
  });

  group('the steps are the weights of the gym', () {
    WeightSteps of(LoadType type, {GymEquipment gym = GymEquipment.defaults, double? own}) {
      final g = gym.gridFor(exerciseId: 'x', type: type);
      return WeightSteps(own: own, values: g.values, maxLoad: g.maxLoad, allowNegative: type == LoadType.assisted);
    }

    test('dumbbells go along your list, however uneven', () {
      final s = of(LoadType.dumbbell, gym: const GymEquipment(dumbbells: [2, 4, 6, 8, 10, 12.5, 15, 20]));
      expect([s.shown(8, 1), s.shown(10, 1), s.shown(10, -1), s.shown(15, 1), s.shown(20, 1)], [2, 2.5, 2, 5, 5]);
      expect([s.move(10, 1), s.move(12.5, -1)], [12.5, 10]);
      expect(of(LoadType.dumbbell).move(22.5, 1), 25, reason: 'the pair the suggestion would name, not 24.5');
    });

    test('a barbell takes a pair of your smallest plates, a one-sided machine one', () {
      expect(of(LoadType.barbell).shown(60, 1), 5);
      expect(of(LoadType.barbell, gym: const GymEquipment(smallestPlate: 1.25)).shown(60, 1), 2.5);
      expect(of(LoadType.plateOneSide).shown(60, 1), 2.5);
      expect(of(LoadType.barbell).move(0, 1), 5, reason: 'no leap to the empty bar: some bars are lighter');
    });

    test('Weight steps of a machine are what the buttons do', () {
      const gym = GymEquipment(perExercise: {'x': StackSpec(start: 7, step: 5)}, maxLoads: {'x': 50});
      final s = of(LoadType.stack, gym: gym);
      expect([s.move(0, 1), s.move(7, 1), s.move(12, -1), s.move(7, -1)], [7, 12, 7, 0]);
      expect(s.shown(47, 1), 3, reason: 'up to the max load, and the button says so');
      expect(s.shown(50, 1), isNull);
      expect(s.shown(0, -1), isNull);
    });

    test('a weight that is not on the list moves by the gap it lies in', () {
      final s = of(LoadType.stack);
      expect([s.move(61, 1), s.move(61, -1), s.shown(61, 1)], [66, 56, 5]);
    });

    test('assistance goes below zero', () {
      final s = of(LoadType.assisted);
      expect([s.move(-20, 1), s.move(-20, -1), s.move(0, -1)], [-15, -25, -5]);
    });

    test('your own step for the exercise beats all of it', () {
      expect(of(LoadType.stack, own: 1.25).shown(60, 1), 1.25);
      expect(of(LoadType.stack, own: 1.25).withoutOwn.shown(60, 1), 5);
    });

    test('label and move agree from everywhere', () {
      for (final type in LoadType.values) {
        final s = of(type);
        for (var w = type == LoadType.assisted ? -80.0 : 0.0; w <= 120; w += 0.5) {
          for (final d in const [-1, 1]) {
            expect(cleanWeight((s.move(w, d) - w).abs()), s.shown(w, d) ?? 0, reason: '$type from $w');
          }
        }
      }
    });
  });

  test('your own step beats the gym; one that is not above zero is ignored', () {
    expect(const WeightSteps(fallback: 2.5).stepAt(20, 1), 2.5);
    expect(const WeightSteps(own: 1.25, fallback: 2.5).stepAt(20, 1), 1.25);
    expect(const WeightSteps(own: 0, fallback: 2.5).stepAt(20, 1), 2.5);
  });

  test('the step persists per exercise (settings), is read back and can be reset', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final c = SettingsController(db);
    await c.setExerciseStep('a', 1.25);
    await c.setExerciseStep('b', 10);
    var s = SettingsModel.fromMap({SettingsModel.kExerciseSteps: (await db.getSetting(SettingsModel.kExerciseSteps))!});
    expect(s.exerciseSteps, {'a': 1.25, 'b': 10});
    await c.setExerciseStep('a', null);
    s = SettingsModel.fromMap({SettingsModel.kExerciseSteps: (await db.getSetting(SettingsModel.kExerciseSteps))!});
    expect(s.exerciseSteps, {'b': 10.0});
    expect(decodeExerciseSteps('not json'), isEmpty);
  });

  testWidgets('keypad buttons show the step and update when it changes; long-press opens the picker callback', (tester) async {
    var long = 0;
    Widget pad(double step, WeightUnit unit) => MaterialApp(
          home: Scaffold(
            body: WorkoutKeypad(
              field: KeypadField.kg,
              minus: step,
              plus: step,
              unit: unit,
              onStepLongPress: () => long++,
              signToggle: false,
              onDigit: (_) {},
              onDot: () {},
              onBackspace: () {},
              onStep: (_) {},
              onCopy: () {},
              onSign: () {},
              onNext: () {},
              onHide: () {},
            ),
          ),
        );
    await tester.pumpWidget(ProviderScope(child: pad(2, WeightUnit.kg)));
    expect(find.text('−2'), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    await tester.pumpWidget(ProviderScope(child: pad(1.25, WeightUnit.kg)));
    expect(find.text('−1.25'), findsOneWidget);
    expect(find.text('+1.25'), findsOneWidget);
    await tester.pumpWidget(ProviderScope(child: pad(2.5, WeightUnit.lb)));
    expect(find.text('+5.51'), findsOneWidget);
    await tester.longPress(find.byKey(const ValueKey('key-plus-inc')));
    expect(long, 1);
  });
}
