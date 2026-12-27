import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../domain/watch_protocol.dart';
import 'watch_channel.dart';

final watchRecordsProvider = Provider<WatchRecords>((ref) => WatchRecords(ref));

/// What the Watch recorded for a finished workout (null when it recorded nothing).
final heartRecordProvider = StreamProvider.family<HeartRecord?, int>(
  (ref, sessionId) => ref.watch(databaseProvider).watchSettings().map((m) => m[HeartRecord.key(sessionId)]).distinct().map(HeartRecord.decode),
);

/// Who saves the workout to Apple Health, and what the Watch measured.
class WatchRecords {
  WatchRecords(this._ref);
  final Ref _ref;

  static const _kRecording = 'watch_recording';
  static const _kWaiting = 'watch_waiting';

  /// How long the Watch's last word that it records counts. Long, because it may be out of reach for the whole workout; if it never reports
  /// back, [giveUp] has the iPhone save the workout after all.
  static const recordingFresh = Duration(hours: 4);

  /// A workout the Watch was to save but never reported is saved by the iPhone after this.
  static const giveUp = Duration(hours: 12);

  AppDatabase get _db => _ref.read(databaseProvider);
  ({int sid, DateTime at})? _last;

  /// The Watch is recording [sessionId].
  Future<void> seen(int sessionId, DateTime at) async {
    final last = _last;
    if (last != null && last.sid == sessionId && at.difference(last.at) < const Duration(minutes: 1)) return;
    _last = (sid: sessionId, at: at);
    await _db.putSetting(_kRecording, '$sessionId|${at.millisecondsSinceEpoch}');
  }

  Future<bool> isRecording(int sessionId, DateTime now) async {
    final p = (await _db.getSetting(_kRecording))?.split('|');
    if (p == null || p.length != 2 || p[0] != '$sessionId') return false;
    return now.difference(DateTime.fromMillisecondsSinceEpoch(int.tryParse(p[1]) ?? 0)) < recordingFresh;
  }

  Future<List<Map<String, Object?>>> _waiting() async {
    try {
      return [for (final x in jsonDecode(await _db.getSetting(_kWaiting) ?? '[]') as List<Object?>) (x! as Map).cast<String, Object?>()];
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveWaiting(List<Map<String, Object?>> list) => list.isEmpty ? _db.deleteSetting(_kWaiting) : _db.putSetting(_kWaiting, jsonEncode(list));

  /// [session] was finished while the Watch recorded: its word on Apple Health is still to come.
  Future<void> expect(Session session, DateTime end) async {
    final list = await _waiting()..removeWhere((x) => x['sid'] == session.id);
    await _saveWaiting([
      ...list,
      {'sid': session.id, 'name': session.name, 'start': session.startedAt.millisecondsSinceEpoch, 'end': end.millisecondsSinceEpoch},
    ]);
  }

  Future<bool> isExpected(int sessionId) async => (await _waiting()).any((x) => x['sid'] == sessionId);

  /// The Watch finished recording [sessionId]: keep its heart rate, and save the workout from here when it could not. [recorded] is what a Wear OS
  /// watch measured, which goes to Health Connect with it.
  Future<void> arrived(int sessionId, {required bool saved, HeartRecord? heart, Map<String, Object?>? recorded}) async {
    if (heart != null) await _db.putSetting(HeartRecord.key(sessionId), heart.encode());
    final list = await _waiting();
    final mine = list.where((x) => x['sid'] == sessionId).firstOrNull;
    if (saved) {
      await _synced(sessionId);
    } else if (mine != null) {
      await _write(mine, recorded);
    }
    if (mine != null) await _saveWaiting(list..remove(mine));
  }

  /// Workouts the Watch never reported back about.
  Future<void> settle(DateTime now) async {
    final list = await _waiting();
    final late = list.where((x) => now.difference(DateTime.fromMillisecondsSinceEpoch(x['end']! as int)) > giveUp).toList();
    if (late.isEmpty) return;
    for (final x in late) {
      await _write(x);
    }
    await _saveWaiting(list..removeWhere(late.contains));
  }

  Future<void> _write(Map<String, Object?> x, [Map<String, Object?>? recorded]) async {
    if (recorded != null && await _ref.read(watchChannelProvider).save({'start': x['start'], 'end': x['end'], 'title': x['name'], ...recorded})) {
      return _synced(x['sid']! as int);
    }
    final ok = await _ref.read(healthSourceProvider).writeStrengthWorkout(
          start: DateTime.fromMillisecondsSinceEpoch(x['start']! as int),
          end: DateTime.fromMillisecondsSinceEpoch(x['end']! as int),
          title: x['name'] as String?,
        );
    if (ok) await _synced(x['sid']! as int);
  }

  Future<void> _synced(int sessionId) =>
      (_db.update(_db.sessions)..where((t) => t.id.equals(sessionId))).write(const SessionsCompanion(healthSynced: Value(true)));
}
