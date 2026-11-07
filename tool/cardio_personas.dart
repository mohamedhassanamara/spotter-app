// Prints the Phase 2 checkpoint plans: `dart run tool/cardio_personas.dart`.
import 'dart:io';

import 'package:spotter/features/cardio/domain/personas.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_text.dart';

void main() {
  for (final p in [...cardioPersonas, ...cardioGoalPersonas]) {
    stdout.writeln('=' * 78);
    stdout.writeln('PERSONA: ${p.name}');
    stdout.writeln(p.description);
    stdout.writeln('Starting level ${p.level.level} (${p.level.points}/${p.level.maxPoints} points, cap ${p.level.cap}):');
    for (final part in p.level.parts) {
      stdout.writeln('   ${part.name}: ${part.points}/${part.max} (${part.detail})');
    }
    final fz = p.feasibility;
    if (fz != null) stdout.writeln('Feasibility: ${fz.message}');
    if (p.questionnaire.raceGoal != null) {
      final r = planLengthRange(p.questionnaire.raceGoal!, p.level.level, p.questionnaire.runAbility, p.questionnaire.sessionsPerWeek);
      stdout.writeln('Plan length: about ${r.lo}–${r.hi} weeks, depending on how you adapt.');
    }
    final plan = generatePlan(p.input);
    stdout.writeln('');
    stdout.writeln(planOutline(plan));
    for (final n in plan.notes) {
      stdout.writeln('NOTE: $n');
    }
    stdout.writeln('');
    stdout.writeln(planWeeks(plan));
  }
}
