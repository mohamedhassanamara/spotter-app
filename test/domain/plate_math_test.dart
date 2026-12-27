// Plate loadouts, the cost of changing weight between sets, stack add-ons, and add-only warm-up paths.
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/load_types.dart';
import 'package:spotter/core/domain/plates.dart';

void main() {
  final inv = PlateInventory.defaults;
  const twoSided = PlateSpec(twoSided: true);
  const horn = PlateSpec(twoSided: false);
  const barbell = PlateSpec(twoSided: true, base: 20, baseIncluded: true);

  group('plate inventory', () {
    test('defaults: 20, 15, 10, 5, 2.5 and a 1.25 row with none until you add some', () {
      expect(inv.plates, [20, 15, 10, 5, 2.5]);
      expect(inv.countOf(1.25), 0);
      expect(inv.smallest, 2.5);
      expect(inv.withCount(1.25, 2).smallest, 1.25);
    });

    test('survives a settings round trip, and old settings keep exactly their smallest plate', () {
      final g = GymEquipment(plateInventory: inv.withCount(1.25, 2));
      final back = GymEquipment.decode(g.encode());
      expect(back.plates.countOf(1.25), 2);
      expect(back.smallestPlate, 1.25);
      final old = GymEquipment.decode('{"smallest_plate":5}');
      expect(old.plates.plates, [20, 15, 10, 5]);
      expect(old.smallestPlate, 5);
    });
  });

  group('loadouts (the fewest plates)', () {
    test('two-sided machine, plates only: 60 kg logged is 30 per side = 20 + 10', () {
      expect(PlateMath.loadoutFor(60, twoSided, inv)!.list, [20, 10]);
    });

    test('one-sided horn: 57.5 kg is 20 + 20 + 15 + 2.5 on the horn', () {
      expect(PlateMath.loadoutFor(57.5, horn, inv)!.list, [20, 20, 15, 2.5]);
    });

    test('barbell includes the bar: 100 kg is 40 per side = 20 + 20', () {
      expect(PlateMath.loadoutFor(100, barbell, inv)!.list, [20, 20]);
      expect(PlateMath.loadoutFor(20, barbell, inv)!.isEmpty, isTrue, reason: 'the empty bar');
    });

    test('a Smith machine whose bar counts: its own bar weight comes off the number', () {
      const smith = PlateSpec(twoSided: true, base: 15, baseIncluded: true);
      expect(PlateMath.loadoutFor(55, smith, inv)!.list, [20]);
      expect(PlateMath.weightOf(PlateMath.loadoutFor(55, smith, inv)!, smith), 55);
    });

    test('only plates you have: 1.25 kg weights need 1.25 kg plates, counts limit the load', () {
      expect(PlateMath.loadoutFor(2.5, twoSided, inv), isNull, reason: '1.25 per side needs a 1.25 plate');
      expect(PlateMath.loadoutFor(2.5, twoSided, inv.withCount(1.25, 2))!.list, [1.25]);
      final few = PlateInventory({20: 2, 5: 2});
      expect(PlateMath.loadoutFor(60, twoSided, few), isNull, reason: 'one 20 per side only: 30 per side is 20 + 5 + 5 > 1 of each? 5 has one per side');
      expect(PlateMath.loadoutFor(50, twoSided, few)!.list, [20, 5]);
    });

    test('the grid stops at what the plates can load', () {
      final small = GymEquipment(plateInventory: PlateInventory({20: 2, 5: 2}));
      final g = small.gridFor(exerciseId: 'press', type: LoadType.plateBothSides);
      expect(g.values.last, 50);
    });
  });

  group('transition cost between sets', () {
    test('going up by adding up to two plates per side is easy; the text says what to add', () {
      final from = PlateMath.loadoutFor(50, twoSided, inv)!; // 20 + 5
      final m = PlateMath.move(from, 60, twoSided, inv)!;
      expect(m.easy, isTrue);
      expect(m.text, '+5 each side');
      final m2 = PlateMath.move(from, 70, twoSided, inv)!; // 35 per side = +10
      expect(m2.easy, isTrue);
      expect(m2.text, '+10 each side');
    });

    test('going down by removing plates is easy', () {
      final from = PlateMath.loadoutFor(60, twoSided, inv)!; // 20 + 10
      final m = PlateMath.move(from, 40, twoSided, inv)!; // 20 per side: remove 10
      expect(m.easy, isTrue);
      expect(m.text, 'remove 10 each side');
    });

    test('taking some off and putting others on is awkward', () {
      final from = PlateMath.loadoutFor(60, twoSided, inv)!; // 20 + 10
      final m = PlateMath.move(from, 50, twoSided, inv)!; // 25 per side: 20 + 5, so swap the 10 for a 5
      expect(m.easy, isFalse);
      expect(m.text, 'remove 10, add 5 each side');
    });

    test('more than two plates per side is awkward even when only adding', () {
      final from = PlateMath.loadoutFor(40, twoSided, inv)!; // 20
      final m = PlateMath.move(from, 75, twoSided, inv)!; // 37.5 per side = +17.5 = 15 + 2.5 (two plates): easy
      expect(m.easy, isTrue);
      final from2 = PlateMath.loadoutFor(80, twoSided, inv)!; // 20 + 20
      final m3 = PlateMath.move(from2, 80 + 2 * 17.5, twoSided, inv.withCount(1.25, 4))!; // +17.5 = 15 + 2.5: two plates
      expect(m3.easy, isTrue);
      final m4 = PlateMath.move(from2, 80 + 2 * 18.75, twoSided, inv.withCount(1.25, 4))!; // +18.75 = 15 + 2.5 + 1.25: three plates
      expect(m4.easy, isFalse);
    });

    test('one horn works the same way, without "each side"', () {
      final from = PlateMath.loadoutFor(50, horn, inv)!; // 20 + 20 + 10
      final m = PlateMath.move(from, 55, horn, inv)!;
      expect(m.easy, isTrue);
      expect(m.text, '+5');
    });

    test('the first load starts from nothing', () {
      final m = PlateMath.move(null, 45, twoSided, inv.withCount(1.25, 2))!;
      expect(m.text, 'Load 20 + 2.5 each side');
      expect(m.easy, isTrue);
    });

    test('a barbell goes from 60 to 80 by adding a 10 per side', () {
      final from = PlateMath.loadoutFor(60, barbell, inv)!; // 20 per side
      expect(PlateMath.move(from, 80, barbell, inv)!.text, '+10 each side');
    });

    test('stacks, cables, dumbbells and assisted stacks are always easy', () {
      const gym = GymEquipment();
      for (final t in [LoadType.stack, LoadType.dumbbell, LoadType.assisted, LoadType.kettlebell]) {
        final model = gym.modelFor('x', t);
        expect(model.plateBased, isFalse, reason: t.name);
        expect(model.easy(null, 37.5), isTrue);
        expect(model.easy(null, -12.5), isTrue);
      }
      expect(gym.modelFor('x', LoadType.plateOneSide).plateBased, isTrue);
      expect(gym.modelFor('x', LoadType.barbell).plateBased, isTrue);
    });

    test('the plates on the machine are tracked set by set', () {
      final model = const GymEquipment().modelFor('press', LoadType.plateBothSides);
      final chain = model.chain([20, 40, 60, 60, 50]);
      expect(chain.map((m) => m!.text), ['Load 10 each side', '+10 each side', '+10 each side', 'Same plates', 'remove 10, add 5 each side']);
      expect(chain.last!.easy, isFalse);
    });
  });

  group('stack add-ons', () {
    test('a 1.25 and a 2.5 kg add-on make the stack finer: 5, 6.25, 7.5, 8.75, 10', () {
      const gym = GymEquipment(stack: StackSpec(start: 5, step: 5, addOns: [1.25, 2.5]));
      final g = gym.gridFor(exerciseId: 'pec', type: LoadType.stack);
      expect(g.values.take(6), [5, 6.25, 7.5, 8.75, 10, 11.25]);
      expect(g.next(50), 51.25);
    });

    test('per-exercise add-ons, assisted stacks included', () {
      const gym = GymEquipment(perExercise: {'pullup': StackSpec(start: 5, step: 5, addOns: [2.5])});
      final g = gym.gridFor(exerciseId: 'pullup', type: LoadType.assisted);
      expect(g.contains(-27.5), isTrue);
      expect(g.contains(-25), isTrue);
    });

    test('add-ons survive a settings round trip', () {
      const gym = GymEquipment(stack: StackSpec(start: 5, step: 5, addOns: [1.25]));
      expect(GymEquipment.decode(gym.encode()).stack.addOns, [1.25]);
    });
  });

  group('warm-ups that only add plates', () {
    test('a barbell at 100 kg: every warm-up is the previous one plus plates, ending inside the working loadout', () {
      final path = PlateMath.addOnlyPath(100, [45, 65, 85], barbell, inv)!;
      expect(path.length, 3);
      for (var i = 1; i < path.length; i++) {
        expect(path[i].loadout.contains(path[i - 1].loadout), isTrue);
        expect(path[i].weight, greaterThan(path[i - 1].weight));
      }
      expect(path.last.weight, lessThan(100));
      expect(path.first.weight, greaterThanOrEqualTo(20));
      // closest to the pyramid it can get with plates: 40, 60, 80 or similar
      for (var i = 0; i < 3; i++) {
        expect((path[i].weight - [45, 65, 85][i]).abs(), lessThanOrEqualTo(10));
      }
    });

    test('the plate change of each warm-up is shown', () {
      final path = PlateMath.addOnlyPath(100, [60], barbell, inv)!;
      expect(path.single.move.text, startsWith('Load'));
    });

    test('a one-horn machine needs at least one plate and stays under the working load', () {
      final path = PlateMath.addOnlyPath(80, [36, 52, 68], horn, inv)!;
      expect(path.length, 3);
      expect(path.first.loadout.count, greaterThanOrEqualTo(1));
      expect(path.last.weight, lessThan(80));
    });

    test('too few plates for that many warm-ups gives no path (the caller snaps instead)', () {
      expect(PlateMath.addOnlyPath(30, [10, 15, 20, 25], twoSided, inv), isNull);
    });
  });
}
