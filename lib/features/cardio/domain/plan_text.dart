import 'plan_models.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _d(DateTime d) => '${_days[d.weekday - 1]} ${d.month}/${d.day}';

/// Plain-text rendering of a plan (used by the checkpoint report and debugging).
String planOutline(CardioPlan p) {
  final b = StringBuffer('${p.title}\nStarting level ${p.startLevel} · starts ${_d(p.start)}\n\nPhase outline\n');
  for (final ph in p.phases) {
    b.writeln('  ${ph.name} (weeks ${ph.firstWeek}–${ph.lastWeek}): ${ph.purpose}');
  }
  b.writeln('\nWeekly load (load = Σ minutes in zone × zone weight):');
  for (final w in p.weeks) {
    b.writeln('  W${w.index.toString().padLeft(2)} ${w.phase.padRight(8)} ${w.isEasy ? 'easy ' : '     '} load ${w.load.round().toString().padLeft(3)} · ${w.minutes} min · ${w.sessions.length} sessions');
  }
  return b.toString();
}

String planWeeks(CardioPlan p, {int from = 1, int to = 4}) {
  final b = StringBuffer();
  for (final w in p.weeks.where((w) => w.index >= from && w.index <= to)) {
    b.writeln('Week ${w.index} · ${w.phase}${w.isEasy ? ' · EASY WEEK' : ''} · load ${w.load.round()} · ${w.minutes} min');
    if (w.note != null) b.writeln('  note: ${w.note}');
    for (final s in w.sessions) {
      b.writeln('  ${_d(p.dateOf(s))} · ${s.title ?? s.type.label} · ${s.modality.label} · ${s.minutes} min · load ${s.load.round()}');
      b.writeln('      ${s.structure}');
      b.writeln('      why: ${s.why}');
    }
  }
  return b.toString();
}
