import 'exercise_info.dart';
import 'v2/library_meta.dart';

/// Everything an exercise can need. [key] is the word in library.json's `kit`, written by tool/exercise_media/to_app.py from what the
/// exercise's picture shows. Each has its own drawing (gear_icon.dart).
enum Gear {
  barbell('barbell', 'Barbell'),
  ezBar('ez_bar', 'EZ bar'),
  trapBar('trap_bar', 'Trap bar'),
  tricepsBar('triceps_bar', 'Triceps bar'),
  landmine('landmine', 'Landmine'),
  smith('smith', 'Smith machine'),
  dumbbells('dumbbells', 'Dumbbells'),
  dumbbell('dumbbell', 'Dumbbell'),
  kettlebells('kettlebells', 'Kettlebells'),
  kettlebell('kettlebell', 'Kettlebell'),
  plate('plate', 'Weight plate'),
  cable('cable', 'Cable'),
  ropeHandle('rope_handle', 'Rope handle'),
  ankleStrap('ankle_strap', 'Ankle strap'),
  machine('machine', 'Machine'),
  band('band', 'Resistance band'),
  medicineBall('medicine_ball', 'Medicine ball'),
  exerciseBall('exercise_ball', 'Exercise ball'),
  halfBall('half_ball', 'BOSU ball'),
  smallBall('small_ball', 'Small ball'),
  foamRoller('foam_roller', 'Foam roller'),
  abWheel('ab_wheel', 'Ab wheel'),
  bench('bench', 'Bench'),
  preacherBench('preacher_bench', 'Preacher bench'),
  backExtension('back_extension', 'Back extension bench'),
  pullUpBar('pull_up_bar', 'Pull-up bar'),
  lowBar('low_bar', 'Bar'),
  dipBars('dip_bars', 'Dip bars'),
  dipBelt('dip_belt', 'Dip belt'),
  armBlaster('arm_blaster', 'Arm blaster'),
  step('step', 'Step'),
  box('box', 'Box'),
  wall('wall', 'Wall'),
  straps('straps', 'Suspension straps'),
  rings('rings', 'Rings'),
  towel('towel', 'Towel'),
  battleRopes('battle_ropes', 'Battle ropes'),
  climbingRope('climbing_rope', 'Climbing rope'),
  wristRoller('wrist_roller', 'Wrist roller'),
  sledgehammer('sledgehammer', 'Sledgehammer'),
  tire('tire', 'Tire'),
  pole('pole', 'Pole'),
  powerRack('power_rack', 'Power rack'),
  balanceBoard('balance_board', 'Balance board'),
  slidingDisc('sliding_disc', 'Sliding disc'),
  armSlings('arm_slings', 'Arm slings'),
  bodyweight('', 'Bodyweight');

  const Gear(this.key, this.label);
  final String key;
  final String label;

  static final _byKey = {for (final g in values) g.key: g};
  static Gear? of(String key) => _byKey[key];
}

/// What [e] needs: for our own exercises exactly what the picture shows, for one someone added what they picked for it.
/// Empty when nothing is known.
List<Gear> gearFor(ExerciseInfo e) {
  final kit = LibraryMeta.kitOf(e.id);
  if (kit != null) return kit.isEmpty ? const [Gear.bodyweight] : [for (final k in kit) ?Gear.of(k)];
  return switch ((e.equipment ?? '').toLowerCase()) {
    'barbell' => const [Gear.barbell],
    'e-z curl bar' => const [Gear.ezBar],
    'dumbbell' => const [Gear.dumbbells],
    'kettlebells' => const [Gear.kettlebell],
    'cable' => const [Gear.cable],
    'machine' => [e.name.toLowerCase().contains('smith') ? Gear.smith : Gear.machine],
    'bands' => const [Gear.band],
    'body only' => const [Gear.bodyweight],
    'medicine ball' => const [Gear.medicineBall],
    'exercise ball' => const [Gear.exerciseBall],
    'foam roll' => const [Gear.foamRoller],
    _ => const [],
  };
}
