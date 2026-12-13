import 'companion.dart';

/// Frequency control: decides whether a line may play now. One line on screen at a time; a more important one replaces
/// it, a less important one is dropped (key moments always win). In Normal, at most one non-key line per set ("slot");
/// in Chatty, non-key lines keep a few seconds apart; in Quiet, only key lines.
class CompanionDirector {
  CompanionDirector({this.frequency = CompanionFrequency.normal});

  CompanionFrequency frequency;

  /// Muted for the rest of this workout (long-press on the bubble).
  bool muted = false;

  /// Line ids said in this workout: never repeated.
  final Set<String> used = {};

  final Set<String> _slotsSpoken = {};
  CompanionEvent? _showing;
  DateTime _showingUntil = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastMinor = DateTime.fromMillisecondsSinceEpoch(0);

  static const chattyGap = Duration(seconds: 6);

  CompanionEvent? showingAt(DateTime now) => now.isBefore(_showingUntil) ? _showing : null;

  /// May [e] play at [now]? [slot] names the set the line belongs to (null: not tied to a set).
  bool allows(CompanionEvent e, DateTime now, {String? slot}) {
    if (muted && e.inWorkout) return false;
    if (!frequency.allows(e.level)) return false;
    final current = showingAt(now);
    if (current != null && e.priority <= current.priority) return false;
    if (e.level != Chattiness.key) {
      if (frequency == CompanionFrequency.normal && slot != null && _slotsSpoken.contains(slot)) return false;
      // Chatty still breathes between small lines.
      if (frequency == CompanionFrequency.chatty && now.difference(_lastMinor) < chattyGap) return false;
    }
    return true;
  }

  /// Records that [line] plays from [now] for [duration].
  void record(CompanionEvent e, String lineId, DateTime now, Duration duration, {String? slot}) {
    if (e.inWorkout) used.add(lineId);
    _showing = e;
    _showingUntil = now.add(duration);
    if (e.level != Chattiness.key) {
      _lastMinor = now;
      if (slot != null) _slotsSpoken.add(slot);
    }
  }

  /// The line on screen ended early (tapped away, or the voice finished).
  void clear() => _showingUntil = DateTime.fromMillisecondsSinceEpoch(0);

  /// A new workout: lines may be said again, slots are fresh, mute is lifted.
  void resetWorkout() {
    used.clear();
    _slotsSpoken.clear();
    muted = false;
    clear();
  }
}
