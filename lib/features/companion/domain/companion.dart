import '../../readiness/domain/readiness.dart';
import '../rig/mascot_pose.dart';

/// How Spotter sounds. Picked from the situation, never a setting.
enum CompanionTone { focused, hype, calm, firm, playful, encouraging }

/// How chatty a line is: [key] lines always play (unless Spotter is off or muted), [normal] ones from Normal up,
/// [chatty] ones only in Chatty.
enum Chattiness { key, normal, chatty }

/// Settings → Spotter → Frequency.
enum CompanionFrequency {
  quiet('Quiet', 'Only the big moments: PRs, rank-ups, ego sets, the finish'),
  normal('Normal', 'At most one line per set, plus the big moments'),
  chatty('Chatty', 'Rest countdowns and every little win');

  const CompanionFrequency(this.label, this.blurb);
  final String label, blurb;

  static CompanionFrequency fromName(String? n) => values.where((v) => v.name == n).firstOrNull ?? normal;

  bool allows(Chattiness c) => switch (this) {
        quiet => c == Chattiness.key,
        normal => c != Chattiness.chatty,
        chatty => true,
      };
}

/// Everything Spotter reacts to. [priority]: a higher one replaces a lower line on screen; never the reverse.
enum CompanionEvent {
  // Workout.
  workoutStart(30, Chattiness.normal, MascotState.waving),
  firstSet(20, Chattiness.normal, MascotState.watching),
  rankWithinReach(40, Chattiness.normal, MascotState.watching),
  beatLastTime(60, Chattiness.normal, MascotState.hyped),
  pr(100, Chattiness.key, MascotState.pr),
  goodOverride(60, Chattiness.normal, MascotState.hyped),
  missedMinimum(70, Chattiness.key, MascotState.thinking),
  egoSet(80, Chattiness.key, MascotState.concerned),
  restStart(10, Chattiness.chatty, MascotState.resting),
  rest30s(10, Chattiness.chatty, MascotState.resting),
  restNext(15, Chattiness.normal, MascotState.watching),
  lastExercise(25, Chattiness.normal, MascotState.watching),
  workoutFinished(90, Chattiness.key, MascotState.hyped),
  // After the workout.
  afterCongrats(50, Chattiness.key, MascotState.hyped),
  afterRankUp(100, Chattiness.key, MascotState.rankUp),
  afterStreak(70, Chattiness.key, MascotState.hyped),
  // Outside workouts.
  homeGreeting(30, Chattiness.key, MascotState.waving),
  streakLastChance(50, Chattiness.key, MascotState.waving),
  restDay(30, Chattiness.key, MascotState.sleepy),
  comeback(40, Chattiness.key, MascotState.waving);

  const CompanionEvent(this.priority, this.level, this.state);
  final int priority;
  final Chattiness level;

  /// The pose Spotter strikes while saying it.
  final MascotState state;

  /// Lines said during a workout (the ones that must never repeat in one workout).
  bool get inWorkout => index <= workoutFinished.index;
}

/// What Spotter knows about the moment: picks the tone.
class CompanionSituation {
  const CompanionSituation({this.readiness, this.fatigued = false, this.wins = 0});

  /// Today's readiness band (null: unknown or calibrating).
  final ReadinessBand? readiness;

  /// Muscles this workout trains are still fatigued.
  final bool fatigued;

  /// PRs + lifts that beat last time in this workout (for the finish).
  final int wins;

  bool get lowBattery => readiness == ReadinessBand.yellow || readiness == ReadinessBand.red || fatigued;
}

/// The tone for [e] in situation [s]: focused around sets, hype for wins, calm on low readiness or fatigue, firm but kind
/// on ego sets, playful on Home and rest days, encouraging after a missed set.
CompanionTone toneFor(CompanionEvent e, CompanionSituation s) => switch (e) {
      CompanionEvent.pr ||
      CompanionEvent.beatLastTime ||
      CompanionEvent.goodOverride ||
      CompanionEvent.afterCongrats ||
      CompanionEvent.afterRankUp ||
      CompanionEvent.afterStreak =>
        CompanionTone.hype,
      CompanionEvent.egoSet => CompanionTone.firm,
      CompanionEvent.missedMinimum => CompanionTone.encouraging,
      CompanionEvent.workoutFinished => s.wins > 0 ? CompanionTone.hype : (s.lowBattery ? CompanionTone.calm : CompanionTone.focused),
      CompanionEvent.homeGreeting => s.lowBattery ? CompanionTone.calm : CompanionTone.playful,
      CompanionEvent.streakLastChance || CompanionEvent.restDay || CompanionEvent.comeback => CompanionTone.playful,
      CompanionEvent.workoutStart ||
      CompanionEvent.firstSet ||
      CompanionEvent.rankWithinReach ||
      CompanionEvent.restStart ||
      CompanionEvent.rest30s ||
      CompanionEvent.restNext ||
      CompanionEvent.lastExercise =>
        s.lowBattery ? CompanionTone.calm : CompanionTone.focused,
    };

/// The mascot pose for a tone where the event's own pose is neutral (a calm start looks concerned, not waving).
MascotState stateFor(CompanionEvent e, CompanionTone tone) {
  if (tone == CompanionTone.calm && (e == CompanionEvent.workoutStart || e == CompanionEvent.homeGreeting)) return MascotState.concerned;
  return e.state;
}

/// Voice per tone: hype a bit faster and higher, calm slower and lower (multipliers on the system defaults).
({double rate, double pitch}) voiceFor(CompanionTone t) => switch (t) {
      CompanionTone.hype => (rate: 1.1, pitch: 1.12),
      CompanionTone.calm => (rate: 0.88, pitch: 0.95),
      CompanionTone.firm => (rate: 0.95, pitch: 0.92),
      CompanionTone.playful => (rate: 1.04, pitch: 1.08),
      CompanionTone.encouraging => (rate: 1.0, pitch: 1.02),
      CompanionTone.focused => (rate: 1.02, pitch: 1.0),
    };
