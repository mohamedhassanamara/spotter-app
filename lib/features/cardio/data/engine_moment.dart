import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../domain/engine_rank.dart';
import 'cardio_providers.dart';
import 'cardio_settings.dart';

/// Finds the Engine rank-ups nobody has seen yet.
///
/// The rank follows VO2 max, and that is not written by Spotter: the watch works it out and it reaches Health some time after an outdoor session,
/// from seconds to hours. So the end of a session, Home and Cardio all ask, and a rank-up waits until it was really shown ([shown]).
class EngineMoment {
  EngineMoment(this._ref);
  final Ref _ref;

  /// Longer than this nobody waits for Health.
  static const patience = Duration(seconds: 5);

  /// The rank as of now, and the one it went up from when that has not been shown. A first rank and a drop are taken note of quietly.
  Future<({EngineRank? rank, (EngineRank, EngineRank)? up})> check() async {
    // From the database, not the settings provider: that one stands still while no screen listens to it.
    final db = _ref.read(databaseProvider);
    final seen = double.tryParse(await db.getSetting(CardioSettings.kEngineSeen) ?? ''), peak = double.tryParse(await db.getSetting(CardioSettings.kEnginePeak) ?? '');
    // The body data is read once and kept: read it again only when there is a new VO2 max.
    final newest = await _ref.read(cardioHealthSourceProvider).latestVo2Max().timeout(patience, onTimeout: () => null);
    var snap = await _ref.read(cardioSnapshotProvider.future).timeout(patience);
    if (newest != null && newest.value != snap.vo2Max) {
      _ref.invalidate(cardioSnapshotProvider);
      snap = await _ref.read(cardioSnapshotProvider.future).timeout(patience);
    }
    final pct = snap.vo2Percentile;
    if (pct == null) return (rank: null, up: null);
    final rank = engineRankFromPercentile(pct), control = _ref.read(cardioSettingsControllerProvider);
    if (peak == null || rank.position > peak) await control.setEnginePeak(rank.position);
    final before = seen == null ? null : engineRankAt(seen);
    if (before != null && rank.ordinal > before.ordinal) return (rank: rank, up: (before, rank));
    if (seen != rank.position) await control.setEngineSeen(rank.position);
    return (rank: rank, up: null);
  }

  /// [rank] was celebrated: it isn't again.
  Future<void> shown(EngineRank rank) => _ref.read(cardioSettingsControllerProvider).setEngineSeen(rank.position);
}

final engineMomentProvider = Provider((ref) => EngineMoment(ref));
