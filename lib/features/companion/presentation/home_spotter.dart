import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/ui/ui.dart' show Motion, Reveal, Swap;
import '../../gamification/domain/streaks.dart';
import '../../workout/presentation/workout_actions.dart' show nextRoutine;
import '../application/companion_controller.dart';
import '../domain/companion.dart';
import '../domain/message_library.dart' show CompanionLine;
import '../rig/mascot_pose.dart';
import '../application/spotter_notifications.dart' show spotterDailyLine;
import 'spotter_reaction.dart';

/// Days without a workout that make the next visit a comeback.
const int comebackDays = 7;

/// What Spotter says on Home: a comeback after a long break, the streak's last chance, a cheer when today is already
/// trained, a rest-day line in the evening of a day off, otherwise the greeting.
CompanionEvent homeEvent({required DayStreak? streak, required DateTime now, DateTime? lastWorkout}) {
  if (lastWorkout != null && dateOnly(now).difference(dateOnly(lastWorkout)).inDays >= comebackDays) return CompanionEvent.comeback;
  switch (streak?.safety) {
    case StreakSafety.lastChance:
      return CompanionEvent.streakLastChance;
    case StreakSafety.trainedToday:
      return CompanionEvent.afterStreak;
    case StreakSafety.safe || StreakSafety.oneRestDay when now.hour >= 19:
      return CompanionEvent.restDay;
    default:
      return CompanionEvent.homeGreeting;
  }
}

/// Home's Spotter, at the top under the date: a bigger mascot with the line of the day. It speaks once per event per day;
/// coming back to Home later shows it without saying it again.
class HomeSpotter extends ConsumerWidget {
  const HomeSpotter({super.key, this.onTap});

  /// Tapping Spotter: Home opens its sheet (character, special Spotter, gear, settings).
  final VoidCallback? onTap;

  static final _said = <String>{};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(currentCompanionSettingsProvider).enabled) return const Reveal(child: null);
    final history = ref.watch(historyProvider).value;
    final streak = ref.watch(dayStreakProvider);
    final lib = ref.watch(messageLibraryProvider).value;
    // The room Spotter takes (88, and 12 under it), so nothing below moves when it arrives.
    if (history == null || lib == null) return _slot('loading', const SizedBox(height: 100));
    final now = ref.watch(clockProvider)();
    final last = history.sessions.isEmpty ? null : history.sessions.last.startedAt;
    final event = homeEvent(streak: streak, now: now, lastWorkout: last);
    final readiness = ref.watch(todayReadinessProvider);
    final band = readiness == null || readiness.calibrating ? null : readiness.band;
    final routines = ref.watch(routinesProvider).value ?? const [];
    final lastRoutineId = history.sessions.reversed.where((s) => s.routineId != null).firstOrNull?.routineId;
    final next = nextRoutine(routines, lastRoutineId);
    final key = '${now.year}-${now.month}-${now.day}:${event.name}';
    final speak = !_said.contains(key);
    if (speak) _said.add(key);
    final values = <String, String>{
      if (band != null) 'readiness': band.name,
      if (streak != null && streak.days > 0) 'streak': '${streak.days}',
      if (next != null) 'routine': next.routine.name,
      if (last != null) 'days': '${dateOnly(now).difference(dateOnly(last)).inDays}',
    };
    final situation = CompanionSituation(readiness: band);
    final line = spotterDailyLine(lib, event, now, values, situation: situation) ?? spotterDailyLine(lib, CompanionEvent.homeGreeting, now, values) ?? (next == null ? const CompanionLine(id: 'home-no-plan', text: 'Pick a plan and I tell you what to lift, set by set.', event: CompanionEvent.homeGreeting, tone: CompanionTone.hype) : null);
    return _slot(
      event.name,
      Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SpotterReaction(
        key: ValueKey('home-spotter-${event.name}'),
        event: event,
        speak: speak,
        held: line,
        size: 88,
        restingPose: event == CompanionEvent.restDay ? MascotState.sleepy : (event == CompanionEvent.homeGreeting ? MascotState.idle : null),
        situation: situation,
        values: values,
        onMascotTap: onTap,
      ),
      ),
    );
  }

  Widget _slot(String id, Widget child) => Reveal(child: Swap(id: id, duration: Motion.medium, child: child));
}
