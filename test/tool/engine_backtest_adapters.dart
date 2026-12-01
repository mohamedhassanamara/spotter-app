// Adapters from the backtest's engine-agnostic input to the frozen round-3 engine ("before") and the live engine ("after").
import 'dart:math' as math;

import 'package:drift/drift.dart' show GeneratedDatabase;
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/coach/domain/energy.dart';

import '../../tool/engine_backtest.dart';
import 'legacy/suggestion_engine_r3.dart' as old;

/// The round-3 engine, classified from its own explanation lines.
BtEngine legacyEngine() => (BtInput i) {
      final s = const old.SuggestionEngine().suggest(old.SuggestionInput(
        range: i.range,
        targetSets: i.targetSets,
        targetRir: i.targetRir,
        increment: Increments.defaults.of(i.info.equipmentKind),
        equipment: i.info.equipmentKind,
        history: i.history,
        readiness: old.ExerciseReadiness(score: i.readinessScore, calibrating: false),
        now: i.now,
        bodyweight: i.bodyweight,
        assisted: i.assisted,
        rangeMatched: i.rangeMatched,
        grid: i.grid,
        compound: i.info.isCompound,
        fatigued: i.fatigued,
        energy: EnergyContext.none,
      ));
      final rule = s.why.firstWhere((w) => w.startsWith('Rule:'), orElse: () => '');
      String tag;
      if (s.kind == SuggestionKind.egoFreeze) {
        tag = 'Ego freeze';
      } else if (s.kind == SuggestionKind.calibration) {
        tag = 'Calibration';
      } else if (rule.contains('fell below')) {
        tag = 'Failed';
      } else if (rule.contains('all working sets hit the top')) {
        tag = 'Increase';
      } else if (rule.contains('extend to')) {
        tag = 'Extend';
      } else if (rule.contains('heaviest you have') || rule.contains('max load')) {
        tag = 'Top (no heavier weight)';
      } else if (rule.contains('within') || rule.contains('own the reps')) {
        tag = 'Within range';
      } else if (s.kind == SuggestionKind.seeded) {
        tag = 'Re-anchor';
      } else {
        tag = 'Other';
      }
      String? repeat;
      if (s.headline.startsWith('Repeat')) {
        final line = s.why.firstWhere((w) => w.contains('repeat last session'), orElse: () => '');
        repeat = line.startsWith('Recovery') ? 'recovery' : 'readiness';
      }
      final last = i.history.where((l) => l.hasWorkingSets).toList();
      final lastTop = last.isEmpty ? 0.0 : last.last.topWeight;
      return BtOut(
        rule: tag,
        sets: [for (var k = 0; k < s.sets; k++) (s.weight, s.reps)],
        repeat: repeat,
        reanchor: s.kind == SuggestionKind.seeded,
        why: s.why,
        down: last.isNotEmpty && i.rangeMatched && s.weight < lastTop - 0.01,
        lighter: s.lighterOption != null,
      );
    };

Future<void> writeAfter({
  required Map<String, String> env,
  required TrainingHistory history,
  required Map<String, dynamic> cat,
  required Set<String> bwLoaded,
  required List<(double, DateTime)> weighIns,
  required GymEquipment gym,
  required GeneratedDatabase db,
  required DateTime now,
  required BtResult before,
  required BtResult Function(String, BtEngine, BtAssign) run,
  required String effortText,
}) async {}

// ignore: unused_element
int _unused() => math.max(1, 2);
