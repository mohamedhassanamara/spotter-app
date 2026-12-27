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
}
