import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/format.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/load_types.dart';
import 'package:spotter/core/domain/plates.dart';
import 'package:spotter/core/domain/units.dart';
import 'package:spotter/core/domain/weight_step.dart';
import 'package:spotter/core/providers.dart';

void main() {
  tearDown(() => Units.weight = WeightUnit.kg);

  test('kg is what it always was', () {
    expect([formatKg(102.5), formatKg(61.25), formatKg(60), formatKg(30.0000357), formatKg(-20)], ['102.5', '61.25', '60', '30', '-20']);
    expect(Units.shown(61.25), 61.25);
    expect(Units.stored(61.25), 61.25);
  });

  test('pounds: every half pound comes back exactly as it was typed', () {
    Units.weight = WeightUnit.lb;
    for (var p = 0.0; p <= 1000; p += 0.5) {
      expect(double.parse(formatKg(Units.stored(p))), p);
      expect(formatKg(Units.stored(-p)).replaceFirst('-', ''), formatKg(Units.stored(p)));
    }
    expect(formatVolume(1000), '2,205 lb');
  });

  test('a pounds gym: 45 lb bar, then steps of 5, dumbbells in fives, a stack in tens; what is typed is on the grid', () {
    Units.weight = WeightUnit.lb;
    List<String> first(LoadType t, int n) => [for (final w in GymEquipment.poundDefaults.gridFor(exerciseId: 'x', type: t).values.take(n)) formatKg(w)];
    expect(first(LoadType.barbell, 4), ['45', '50', '55', '60']);
    expect(first(LoadType.dumbbell, 3), ['5', '10', '15']);
    expect(first(LoadType.stack, 3), ['10', '20', '30']);
    expect(first(LoadType.bodyweight, 3), ['0', '5', '10']);
    expect(first(LoadType.kettlebell, 3), ['5', '10', '15']);
    final grid = GymEquipment.poundDefaults.gridFor(exerciseId: 'x', type: LoadType.barbell);
    for (var p = 45.0; p <= 405; p += 5) {
      expect(grid.contains(Units.stored(p)), isTrue, reason: '$p lb');
    }
  });

  test('plates for 135, 155 and 225 lb', () {
    Units.weight = WeightUnit.lb;
    final inv = GymEquipment.poundDefaults.plates;
    String side(double lb) => PlateMath.decompose((Units.stored(lb) - 45 * Units.kgPerLb) / 2, inv, twoSided: true)!.text;
    expect(side(135), '45');
    expect(side(225), '45 + 45');
    expect(side(155), '45 + 10');
  });

  test('switching: an untouched gym becomes the usual one of that unit and back; one set up by hand stays', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final c = SettingsController(db);
    Future<GymEquipment> gym() async => GymEquipment.decode(await db.getSetting(GymEquipment.key));
    await c.setWeightUnit(WeightUnit.lb);
    expect((await gym()).sameGymAs(GymEquipment.poundDefaults), isTrue);
    await c.setWeightUnit(WeightUnit.kg);
    expect((await gym()).sameGymAs(GymEquipment.defaults), isTrue);
    final mine = GymEquipment.defaults.copyWith(smithBar: 11, maxLoads: {'a': 90});
    await db.putSetting(GymEquipment.key, mine.encode());
    await c.setWeightUnit(WeightUnit.lb);
    expect((await gym()).sameGymAs(mine), isTrue);
    expect((await gym()).maxLoads, {'a': 90});
    expect(Increments.pounds.of(EquipmentKind.barbell), closeTo(2.268, 0.001));
  });
}
