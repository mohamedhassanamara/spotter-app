import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/providers.dart';
import '../domain/adaptation.dart';
import '../domain/message_library.dart';
import '../domain/plan_models.dart';
import 'cardio_session_repository.dart';

const _lastKey = 'cardio_msg_last';

final messageLibraryProvider = FutureProvider<MessageLibrary>((ref) async => MessageLibrary.fromJson(await rootBundle.loadString('assets/cardio_messages.json')));

/// Picks coaching messages from the bundled library, never repeating the last one for a group.
class CardioMessages {
  CardioMessages(this._lib, this._db);
  final MessageLibrary? _lib;
  final AppDatabase _db;

  String _sessionTypeKey(PlannedSession p) => switch (p.type) {
        SessionType.runWalk => 'runWalk',
        SessionType.sprints => 'sprints',
        SessionType.tempo || SessionType.intervals || SessionType.machineIntervals => 'hardSession',
        _ => 'steady',
      };

  /// The message for a finished, rated session. Falls back to the decision's plain reason.
  String forResult(AdaptationDecision d, CardioSession row, CardioRecord rec) {
    final lib = _lib;
    if (lib == null) return d.reason;
    final vars = <String, Object>{
      'zone_pct': (row.timeInZonePct ?? 0).round(),
      'next_change': d.ladderDelta > 0 ? 'Next session moves up one step.' : d.ladderDelta < 0 ? 'Next session goes one step back.' : d.action == AdaptAction.repeat ? 'Same session next time.' : 'The plan continues.',
      'minutes': ((row.completionPct ?? 100) / 100 * rec.planned.minutes).round(),
    };
    final last = _readLast();
    final picked = lib.pick(d.messageKey, type: _sessionTypeKey(rec.planned), vars: vars, lastIndex: last, random: Random());
    if (picked == null) return d.reason;
    last[picked.groupKey] = picked.index;
    _db.putSetting(_lastKey, last.entries.map((e) => '${e.key}=${e.value}').join(';'));
    return picked.text;
  }

  Map<String, int> _lastCache = {};
  Map<String, int> _readLast() => _lastCache;
  void seed(String? raw) {
    _lastCache = {
      if (raw != null && raw.isNotEmpty)
        for (final p in raw.split(';')) if (p.contains('=')) p.substring(0, p.lastIndexOf('=')): int.tryParse(p.substring(p.lastIndexOf('=') + 1)) ?? 0,
    };
  }
}

final cardioMessagesProvider = Provider<CardioMessages>((ref) {
  final m = CardioMessages(ref.watch(messageLibraryProvider).value, ref.watch(databaseProvider));
  ref.watch(cardioMessageLastProvider).whenData(m.seed);
  return m;
});

final cardioMessageLastProvider = StreamProvider<String?>((ref) => ref.watch(databaseProvider).watchSettings().map((m) => m[_lastKey]));
