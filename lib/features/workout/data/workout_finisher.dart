import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../watch/data/watch_records.dart';
import '../presentation/rest_timer.dart';
import 'finish_service.dart' show SessionSummary;
import 'session_repository.dart';

final workoutFinisherProvider = Provider<WorkoutFinisher>((ref) => WorkoutFinisher(ref));

/// Ends the workout, wherever Finish was pressed. Apple Health gets exactly one workout: the Watch saves it when it was recording (with heart
/// rate and energy), the iPhone saves it otherwise.
class WorkoutFinisher {
  WorkoutFinisher(this._ref);
  final Ref _ref;

  Future<SessionSummary> finish(ActiveSession session, {DateTime? endedAt, bool? recordedByWatch}) async {
    final records = _ref.read(watchRecordsProvider);
    final now = _ref.read(clockProvider)();
    final end = endedAt != null && endedAt.isBefore(now) ? endedAt : now;
    final byWatch = recordedByWatch ?? await records.isRecording(session.session.id, now);
    await _ref.read(restTimerProvider).stop();
    if (byWatch) await records.expect(session.session, end);
    final summary = await _ref.read(finishServiceProvider).finish(
          sessionId: session.session.id,
          now: now,
          endedAt: end,
          catalog: await _ref.read(catalogProvider.future),
          settings: _ref.read(currentSettingsProvider),
          health: byWatch ? null : _ref.read(healthSourceProvider),
          healthByWatch: byWatch,
        );
    _ref.read(lastSummaryProvider.notifier).set(summary);
    return summary;
  }
}
