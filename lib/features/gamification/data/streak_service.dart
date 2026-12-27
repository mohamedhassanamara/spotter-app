import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/history.dart';
import '../../store/data/store_repository.dart';
import '../domain/streaks.dart';

/// The one place that says which workouts count for the day streak: finished lifting sessions with a working set, and imported cardio sessions.
/// Every caller (Home, Profile, the after-workout streak screen, achievements, the launch recompute) goes through here or through
/// [streakWorkoutStarts] and the imported start times, so they can never disagree about a day. The calculator counts each calendar day once.
class StreakService {
  StreakService(this._db);
  final AppDatabase _db;

  Future<List<DateTime>> importedStarts() async => [for (final r in await _db.select(_db.importedSessions).get()) r.startedAt];

  /// Start times that count, from [history] (lifting) and the imported sessions in the database.
  Future<List<DateTime>> starts(TrainingHistory history) async => [...streakWorkoutStarts(history), ...await importedStarts()];

  /// [without] leaves one cardio session out: the streak as it was before it.
  Future<DayStreak> compute(TrainingHistory history, DateTime now, {int? without}) async => const DayStreakCalculator().compute(
        workoutStarts: [...streakWorkoutStarts(history), for (final r in await _db.select(_db.importedSessions).get()) if (r.id != without) r.startedAt],
        now: now,
        offset: StreakOffset.decode(await _db.getSetting(StreakOffset.settingKey)),
        shieldDays: await StoreRepository(_db).shieldDays(),
      );
}

/// On launch the current and longest streak are worked out again from the workouts themselves (never from a stored counter) and the result is
/// kept in a setting for the diagnostics. Nothing is incremented per workout anywhere.
class StreakRecompute {
  StreakRecompute(this._ref);
  final Ref _ref;
  static const settingKey = 'streak_recomputed';

  Future<DayStreak> run() async {
    final history = await _ref.read(historyProvider.future);
    final now = _ref.read(clockProvider)();
    final db = _ref.read(databaseProvider);
    final s = await StreakService(db).compute(history, now);
    await db.putSetting(settingKey, jsonEncode({'current': s.days, 'longest': s.longestDays, 'at': now.toIso8601String()}));
    return s;
  }
}

final streakRecomputeProvider = Provider((ref) => StreakRecompute(ref));
