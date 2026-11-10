import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../domain/intensity_options.dart';
import '../domain/schedule.dart';
import '../domain/zones.dart';
import 'cardio_history_providers.dart';
import 'cardio_session_repository.dart';
import 'workoutkit_manager.dart';
import 'workoutkit_service.dart';

/// What happened to the session on its way to the Watch.
class SendStatus {
  const SendStatus(this.state, {this.message});

  /// sent | failed | none (not sent, e.g. a phone-only session)
  final String state;
  final String? message;
  bool get sent => state == 'sent';
  bool get failed => state == 'failed';
}

/// The reason to show for a send that did not work, in plain words. Always followed by the recipe, so a session can still be started.
String sendFailureMessage(ScheduleResult r) => switch (r.status) {
      'denied' => 'Spotter is not allowed to add workouts to your Watch. If Spotter is listed in the Settings app of the iPhone you can allow it there; for now use the steps to create the workout yourself.',
      'restricted' => 'Adding workouts to the Watch is restricted on this iPhone (for example by Screen Time or a profile), so Spotter cannot send it.',
      'unsupported' => 'This iPhone has no paired Apple Watch that can take workouts from Spotter (it needs watchOS 10 or later).',
      'notDetermined' => 'Permission to send workouts to your Watch has not been given yet.',
      _ => 'The Watch did not take the workout${r.message == null || r.message!.isEmpty ? '' : ' (${r.message})'}.',
    };

/// Sends a chosen session to the Watch and keeps the session in progress: its send status, and the moment "I'm starting it now" was tapped.
class CardioSendActions {
  CardioSendActions(this._ref);
  final Ref _ref;

  WorkoutKitService get _service => _ref.read(workoutKitServiceProvider);
  static String _statusKey(int id) => 'cardio_send_$id';
  static String _startKey(int id) => 'cardio_start_now_$id';

  Future<String> authorizationState() => _service.authorizationState();

  /// Shows the system's permission sheet (only ever possible once); returns the state after.
  Future<String> requestAuthorization() => _service.requestAuthorization();

  /// Creates the session in progress for [session] (an unfinished one for it is replaced) and sends it. The session exists even when sending fails:
  /// then it carries the reason, and the recipe takes over.
  Future<({int id, ScheduleResult result})> send(ScheduledSession scheduled, IntensityOption option, HrZones zones) async {
    final now = _ref.read(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final session = option.session;
    final day = scheduled.date.isBefore(today) ? today : scheduled.date;
    final repo = _ref.read(cardioSessionRepositoryProvider);
    for (final a in await repo.activeForKey(session.key)) {
      await repo.discard(a.row.id);
    }
    final id = await repo.start(planned: session, at: now, source: 'watch', intensity: option.kind, rangeBias: option.rangeBias);
    ScheduleResult r;
    try {
      r = await _ref.read(workoutKitManagerProvider).schedule(session, option, zones, day);
    } catch (e) {
      r = ScheduleResult('error', message: '$e');
    }
    final db = _ref.read(databaseProvider);
    await db.putSetting(_statusKey(id), jsonEncode({'state': r.ok ? 'sent' : 'failed', if (!r.ok) 'message': sendFailureMessage(r), 'status': r.status}));
    if (r.ok) await _ref.read(workoutKitManagerProvider).attachRecord(session.key, id);
    return (id: id, result: r);
  }

  Future<SendStatus> status(int id) async {
    final raw = await _ref.read(databaseProvider).getSetting(_statusKey(id));
    if (raw == null) return const SendStatus('none');
    try {
      final j = jsonDecode(raw) as Map<String, Object?>;
      return SendStatus(j['state'] as String? ?? 'none', message: j['message'] as String?);
    } catch (_) {
      return const SendStatus('none');
    }
  }

  /// "I'm starting it now": the expected window of the workout begins here.
  Future<void> startingNow(int id) => _ref.read(databaseProvider).putSetting(_startKey(id), _ref.read(clockProvider)().toIso8601String());

  Future<DateTime?> startedNow(int id) async {
    final v = await _ref.read(databaseProvider).getSetting(_startKey(id));
    return v == null ? null : DateTime.tryParse(v);
  }

  /// A session cancelled in Spotter: the record goes, and so does its scheduled workout.
  Future<void> cancel(CardioRecord rec) async {
    await _ref.read(cardioSessionRepositoryProvider).discard(rec.row.id);
    await _ref.read(workoutKitManagerProvider).release(rec.planned.key);
  }
}

final cardioSendActionsProvider = Provider((ref) => CardioSendActions(ref));

final sendStatusProvider = FutureProvider.autoDispose.family<SendStatus, int>((ref, id) => ref.watch(cardioSendActionsProvider).status(id));
