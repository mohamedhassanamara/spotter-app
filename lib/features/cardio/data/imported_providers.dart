import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/domain/dates.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'dart:math' show Random;

import '../../recovery/domain/recovery.dart';
import '../domain/message_library.dart';
import '../domain/session_feedback.dart';
import '../domain/modality.dart';
import '../domain/session_score.dart';
import 'imported_session_repository.dart';

final importedSessionRepositoryProvider = Provider((ref) => ImportedSessionRepository(ref.watch(databaseProvider)));

/// Imported sessions, oldest first.
final importedSessionsProvider = StreamProvider<List<ImportedRecord>>((ref) => ref.watch(importedSessionRepositoryProvider).watchAll());

/// Score of one imported session against the sessions around it.
final sessionScoreProvider = Provider.autoDispose.family<SessionScore?, int>((ref, id) {
  final all = ref.watch(importedSessionsProvider).value;
  final rec = all?.where((r) => r.id == id).firstOrNull;
  if (all == null || rec == null) return null;
  return scoreSession(rec.facts, [for (final r in all) r.facts]);
});

/// Hours in Zone 2 over the last 30 days, from imported sessions.
final zone2HoursMonthProvider = Provider.autoDispose<double>((ref) {
  final from = ref.watch(clockProvider)().subtract(const Duration(days: 30));
  var sec = 0.0;
  for (final r in ref.watch(importedSessionsProvider).value ?? const <ImportedRecord>[]) {
    if (r.start.isBefore(from)) continue;
    sec += r.zoneSeconds[2] ?? 0;
  }
  return sec / 3600;
});

/// Start times of imported sessions: they count for the day streak like lifting sessions do (each calendar day once).
List<DateTime> importedStarts(Ref ref) => [for (final r in ref.watch(importedSessionsProvider).value ?? const <ImportedRecord>[]) r.start];

/// Days since the session before [r] (null for the first one).
int? daysSincePrevious(ImportedRecord r, List<ImportedRecord> all) {
  final before = [for (final x in all) if (x.id != r.id && x.start.isBefore(r.start)) x.end];
  if (before.isEmpty) return null;
  before.sort();
  return dateOnly(r.start).difference(dateOnly(before.last)).inDays;
}

/// The leg muscles an imported session loads, by activity type. Types that do not load the legs in a way the model knows (swimming, rowing,
/// HIIT, …) are left out: they add no leg fatigue.
CardioModality? legModality(String type) => switch (type) {
      'running' || 'walking' || 'hiking' => CardioModality.outdoorRun,
      'cycling' => CardioModality.bike,
      'elliptical' => CardioModality.elliptical,
      'stairs' => CardioModality.stairMachine,
      _ => null,
    };

/// Cardio's fatigue on the legs, for the recovery model. It needs no plan: it reads the zone time of imported sessions (an estimated Zone 2
/// when there was no heart rate).
final cardioFatigueProvider = Provider.autoDispose<List<CardioFatigueInput>>((ref) {
  final rows = ref.watch(importedSessionsProvider).value ?? const <ImportedRecord>[];
  return [
    for (final r in rows)
      if (legModality(r.type) != null)
        CardioFatigueInput(
          at: r.end,
          modality: legModality(r.type)!,
          zoneMinutes: r.zoneSeconds.isNotEmpty ? {for (final e in r.zoneSeconds.entries) e.key: e.value / 60} : {2: r.row.durationSec / 60},
          name: 'Cardio',
        ),
  ];
});

final messageLibraryProvider = FutureProvider<MessageLibrary>((ref) async => MessageLibrary.fromJson(await rootBundle.loadString('assets/cardio_messages.json')));

/// A session's score, personal bests and feedback message, worked out together. The message is chosen with the session id as the seed, so it stays
/// the same every time the page opens.
class SessionVerdict {
  const SessionVerdict({required this.score, required this.bests, required this.feedback, required this.category});
  final SessionScore score;
  final Set<PersonalBest> bests;
  final String? feedback;
  final String category;
}

final sessionVerdictProvider = FutureProvider.autoDispose.family<SessionVerdict?, int>((ref, id) async {
  final all = ref.watch(importedSessionsProvider).value;
  final rec = all?.where((r) => r.id == id).firstOrNull;
  if (all == null || rec == null) return null;
  final lib = await ref.watch(messageLibraryProvider.future);
  final facts = [for (final r in all) r.facts];
  final score = scoreSession(rec.facts, facts);
  final bests = personalBests(rec.facts, facts);
  final gap = daysSincePrevious(rec, all);
  final a = rec.analysis;
  final picked = pickFeedback(lib, analysis: a, score: score, daysSincePrevious: gap, bests: bests, random: Random(id));
  return SessionVerdict(score: score, bests: bests, feedback: picked?.text, category: feedbackCategory(analysis: a, score: score, daysSincePrevious: gap, bests: bests));
});
