/// The plans Spotter offers at the start. Written for this app from common practice: every muscle about twice a week, big lifts first,
/// 2 reps left in the tank, nothing exotic. They become ordinary routines: rename, reorder, swap or delete anything.
class StarterExercise {
  const StarterExercise(this.id, this.name, this.sets, this.min, this.max, this.rest);
  final String id;
  final String name;
  final int sets;
  final int min;
  final int max;

  /// Seconds.
  final int rest;
}

class StarterDay {
  const StarterDay(this.name, this.exercises);
  final String name;
  final List<StarterExercise> exercises;

  int get sets => exercises.fold(0, (n, e) => n + e.sets);

  /// Warm-up sets before [e], lighter to heavier: three before a heavy lift that opens the day, two before the other big ones and
  /// whatever comes first, one before a middling one, none before small ones (what came before has warmed them up).
  int warmupsOf(StarterExercise e) => switch (e.rest) {
        >= 180 => identical(e, exercises.first) ? 3 : 2,
        >= 150 => 2,
        >= 120 => identical(e, exercises.first) ? 2 : 1,
        _ => identical(e, exercises.first) ? 1 : 0,
      };

  /// About how long it takes: 40 s a set, the rests, a minute for each warm-up set and one to change stations.
  int get minutes => (exercises.fold(0, (n, e) => n + e.sets * (40 + e.rest)) / 60 + exercises.fold(0, (n, e) => n + warmupsOf(e)) + exercises.length).round();
}

class StarterPlan {
  const StarterPlan({required this.id, required this.name, required this.pitch, required this.minDays, required this.maxDays, required this.days, this.dumbbellsOnly = false});
  final String id;
  final String name;

  /// One sentence: who it is for.
  final String pitch;
  final int minDays;
  final int maxDays;
  final List<StarterDay> days;
  final bool dumbbellsOnly;

  String get daysText => minDays == maxDays ? '$minDays days a week' : '$minDays–$maxDays days a week';

  /// The plan that fits [days] training days a week.
  static StarterPlan forDays(int days, {bool dumbbellsOnly = false}) => dumbbellsOnly
      ? dumbbells
      : days <= 3
          ? fullBody
          : days == 4
              ? upperLower
              : pushPullLegs;

  /// What stands in when the machine is taken: the same muscles and the same kind of lift on something else, best first. Never what the
  /// day already has, and dumbbells or nothing at all in the plan that only has dumbbells.
  List<String> replacementsFor(StarterDay day, StarterExercise e) => [
        for (final id in (dumbbellsOnly ? _homeReplacements : _gymReplacements)[e.id] ?? const <String>[])
          if (!day.exercises.any((x) => x.id == id)) id,
      ].take(2).toList();

  static const all = [fullBody, upperLower, pushPullLegs, dumbbells];

  static const _squat = StarterExercise('Barbell_Squat', 'Squat', 3, 6, 8, 180);
  static const _bench = StarterExercise('Barbell_Bench_Press_-_Medium_Grip', 'Bench Press', 3, 6, 8, 180);
  static const _deadlift = StarterExercise('Barbell_Deadlift', 'Deadlift', 3, 5, 6, 180);
  static const _rdl = StarterExercise('Romanian_Deadlift', 'Romanian Deadlift', 3, 8, 10, 150);
  static const _press = StarterExercise('Seated_Dumbbell_Press', 'Shoulder Press', 3, 8, 10, 120);
  static const _pulldown = StarterExercise('Wide-Grip_Lat_Pulldown', 'Lat Pulldown', 3, 8, 12, 120);
  static const _row = StarterExercise('Seated_Cable_Rows', 'Cable Row', 3, 8, 12, 120);
  static const _legPress = StarterExercise('Leg_Press', 'Leg Press', 3, 10, 12, 150);
  static const _legCurl = StarterExercise('Lying_Leg_Curls', 'Leg Curl', 3, 10, 12, 90);
  static const _legExtension = StarterExercise('Leg_Extensions', 'Leg Extension', 3, 10, 15, 90);
  static const _calf = StarterExercise('Standing_Calf_Raises', 'Calf Raise', 3, 10, 15, 60);
  static const _lateral = StarterExercise('Side_Lateral_Raise', 'Lateral Raise', 3, 12, 15, 60);
  static const _curl = StarterExercise('Dumbbell_Bicep_Curl', 'Biceps Curl', 3, 10, 12, 60);
  static const _pushdown = StarterExercise('Triceps_Pushdown', 'Triceps Pushdown', 3, 10, 12, 60);
  static const _incline = StarterExercise('Incline_Dumbbell_Press', 'Incline Dumbbell Press', 3, 8, 12, 120);
  static const _rearDelt = StarterExercise('Face_Pull', 'Face Pull', 3, 12, 15, 60);
  static const _crunch = StarterExercise('Cable_Crunch', 'Cable Crunch', 3, 10, 15, 60);

  static const fullBody = StarterPlan(
    id: 'full_body',
    name: 'Full body',
    pitch: 'The best place to start. Everything, every time.',
    minDays: 2,
    maxDays: 3,
    days: [
      StarterDay('Full Body A', [_squat, _bench, _row, _lateral, _curl, _crunch]),
      StarterDay('Full Body B', [_deadlift, _press, _pulldown, _legPress, _pushdown, _calf]),
    ],
  );

  static const upperLower = StarterPlan(
    id: 'upper_lower',
    name: 'Upper / Lower',
    pitch: 'More work per muscle, with a day between.',
    minDays: 4,
    maxDays: 4,
    days: [
      StarterDay('Upper A', [_bench, _row, _press, _pulldown, _curl, _pushdown]),
      StarterDay('Lower A', [_squat, _rdl, _legExtension, _calf, _crunch]),
      StarterDay('Upper B', [_incline, _pulldown, _lateral, _row, _rearDelt, _pushdown]),
      StarterDay('Lower B', [_deadlift, _legPress, _legCurl, _calf, _crunch]),
    ],
  );

  static const pushPullLegs = StarterPlan(
    id: 'push_pull_legs',
    name: 'Push / Pull / Legs',
    pitch: 'For people who like being in the gym.',
    minDays: 5,
    maxDays: 6,
    days: [
      StarterDay('Push', [_bench, _press, _incline, _lateral, _pushdown]),
      StarterDay('Pull', [StarterExercise('Bent_Over_Barbell_Row', 'Barbell Row', 3, 6, 10, 150), _pulldown, _row, _rearDelt, _curl]),
      StarterDay('Legs', [_squat, _rdl, _legPress, _legCurl, _calf]),
    ],
  );

  static const dumbbells = StarterPlan(
    id: 'dumbbells',
    name: 'Dumbbells only',
    pitch: 'A pair of dumbbells and a bench. At home or away.',
    minDays: 2,
    maxDays: 4,
    dumbbellsOnly: true,
    days: [
      StarterDay('Dumbbells A', [
        StarterExercise('edbv1_yn8yg1r', 'Goblet Squat', 3, 8, 12, 120),
        StarterExercise('Dumbbell_Bench_Press', 'Dumbbell Bench Press', 3, 8, 12, 120),
        StarterExercise('One-Arm_Dumbbell_Row', 'One-Arm Row', 3, 8, 12, 90),
        _lateral,
        _curl,
      ]),
      StarterDay('Dumbbells B', [
        StarterExercise('liftoff_dumbbell_romanian_deadlift', 'Romanian Deadlift', 3, 8, 12, 120),
        _press,
        StarterExercise('Dumbbell_Lunges', 'Lunge', 3, 8, 12, 90),
        StarterExercise('Reverse_Flyes', 'Reverse Fly', 3, 12, 15, 60),
        StarterExercise('edbv1_kont8Ut', 'Triceps Extension', 3, 10, 12, 60),
        StarterExercise('Standing_Dumbbell_Calf_Raise', 'Calf Raise', 3, 12, 15, 60),
      ]),
    ],
  );

  static const _gymReplacements = <String, List<String>>{
    'Barbell_Squat': ['Smith_Machine_Squat', 'Leg_Press', 'Split_Squat_with_Dumbbells'],
    'Barbell_Bench_Press_-_Medium_Grip': ['Dumbbell_Bench_Press', 'Leverage_Chest_Press'],
    'Barbell_Deadlift': ['edbv1_jQGwmxN', 'Romanian_Deadlift', 'edbv1_UfePqpx'],
    'Romanian_Deadlift': ['liftoff_dumbbell_romanian_deadlift', 'Stiff-Legged_Barbell_Deadlift'],
    'Seated_Dumbbell_Press': ['edbv1_67n3r98', 'Smith_Machine_Overhead_Shoulder_Press'],
    'Wide-Grip_Lat_Pulldown': ['sp_assisted_pull_up_machine', 'edbv1_7F1DVzn'],
    'Seated_Cable_Rows': ['liftoff_machine_row', 'One-Arm_Dumbbell_Row'],
    'Bent_Over_Barbell_Row': ['liftoff_machine_row', 'One-Arm_Dumbbell_Row'],
    'Leg_Press': ['Smith_Machine_Squat', 'Dumbbell_Lunges'],
    'Lying_Leg_Curls': ['edbv1_Zg3XY7P', 'edbv1_nnmCTLN'],
    'Leg_Extensions': ['edbv1_xdYPUtE', 'Split_Squat_with_Dumbbells'],
    'Standing_Calf_Raises': ['Smith_Machine_Calf_Raise', 'Calf_Press_On_The_Leg_Press_Machine'],
    'Side_Lateral_Raise': ['sp_cable_lateral_raise', 'sp_standing_machine_lateral_raise'],
    'Dumbbell_Bicep_Curl': ['EZ-Bar_Curl', 'Standing_Biceps_Cable_Curl'],
    'Triceps_Pushdown': ['Machine_Triceps_Extension', 'edbv1_kont8Ut'],
    'Incline_Dumbbell_Press': ['Leverage_Incline_Chest_Press', 'Barbell_Incline_Bench_Press_-_Medium_Grip'],
    'Face_Pull': ['Reverse_Machine_Flyes', 'Reverse_Flyes'],
    'Cable_Crunch': ['edbv1_Wgaz7pm', 'Decline_Crunch'],
  };

  static const _homeReplacements = <String, List<String>>{
    'edbv1_yn8yg1r': ['edbv1_HsvHqgf', 'Split_Squat_with_Dumbbells'],
    'Dumbbell_Bench_Press': ['edbv1_I4hDWkc'],
    'One-Arm_Dumbbell_Row': ['edbv1_7vG5o25'],
    'Side_Lateral_Raise': ['edbv1_hxyTtWj', 'edbv1_AQ0mC4Y'],
    'Dumbbell_Bicep_Curl': ['edbv1_slDvUAU'],
    'liftoff_dumbbell_romanian_deadlift': ['edbv1_5eLRITT', 'edbv1_gKozT8X'],
    'Seated_Dumbbell_Press': ['edbv1_Xy4jlWA', 'edbv1_A6wtbuL'],
    'Dumbbell_Lunges': ['Split_Squat_with_Dumbbells', 'edbv1_aXtJhlg'],
    'Reverse_Flyes': ['edbv1_v1qBec9'],
    'edbv1_kont8Ut': ['edbv1_W6PxUkg'],
    'Standing_Dumbbell_Calf_Raise': ['edbv1_1kB3Wmk'],
  };
}
