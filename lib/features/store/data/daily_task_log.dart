import 'dart:convert';

import '../../../core/db/database.dart';
import '../../../core/domain/dates.dart';
import '../domain/daily_tasks.dart';

/// Which of each day's tasks a workout has done (settings `daily_tasks_done`: JSON {yyyy-MM-dd: [task, …]}, the last two weeks).
/// Done is not paid: a task's XP and credits are claimed on Home.
class DailyTaskLog {
  DailyTaskLog(this._db);
  final AppDatabase _db;

  static const key = 'daily_tasks_done';
  static const keepDays = 14;

  static Map<String, Set<DailyTaskKind>> decode(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      return {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
          e.key: {for (final n in (e.value as List<dynamic>)) ?DailyTaskKind.tryParse(n as String)},
      };
    } catch (_) {
      return const {};
    }
  }

  Stream<Map<String, Set<DailyTaskKind>>> watch() => _db.watchSettings().map((m) => decode(m[key]));

  Future<Set<DailyTaskKind>> doneOn(DateTime day) async => decode(await _db.getSetting(key))[dayKey(day)] ?? const {};

  Future<void> markDone(DateTime day, Iterable<DailyTaskKind> tasks) async {
    final all = {for (final e in decode(await _db.getSetting(key)).entries) e.key: {...e.value}};
    (all[dayKey(day)] ??= {}).addAll(tasks);
    final oldest = dayKey(addDays(dateOnly(day), -keepDays));
    all.removeWhere((k, _) => k.compareTo(oldest) < 0);
    await _db.putSetting(key, jsonEncode({for (final e in all.entries) e.key: [for (final k in e.value) k.name]}));
  }
}
