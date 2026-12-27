import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import 'cardio_health_source.dart';
import 'cardio_settings.dart';
import 'cardio_snapshot.dart';

/// Real native-channel source; tests and debug builds override it with a fake.
final cardioHealthSourceProvider = Provider<CardioHealthSource>((ref) => ChannelCardioHealthSource());

final cardioSettingsProvider = StreamProvider<CardioSettings>(
  (ref) => ref.watch(databaseProvider).watchSettings().map(CardioSettings.fromMap),
);

final currentCardioSettingsProvider =
    Provider<CardioSettings>((ref) => ref.watch(cardioSettingsProvider).value ?? const CardioSettings());

final cardioSettingsControllerProvider = Provider((ref) => CardioSettingsController(ref.watch(databaseProvider)));

/// Body data for zones and level, refreshed when the settings change. Clock is injectable for tests.
final cardioSnapshotProvider = FutureProvider<CardioSnapshot>((ref) async {
  final s = ref.watch(currentCardioSettingsProvider);
  final now = ref.watch(clockProvider)();
  return readSnapshot(
    ref.watch(cardioHealthSourceProvider),
    now,
    ageOverride: s.ageOverride,
    sexOverride: s.sexOverride,
    manualMaxHr: s.manualMaxHr,
  );
});
