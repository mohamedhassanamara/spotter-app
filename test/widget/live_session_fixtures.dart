import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/cardio/data/cardio_history_providers.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cardio_settings.dart';
import 'package:spotter/features/cardio/data/live_heart_rate.dart';
import 'package:spotter/features/cardio/data/live_session_controller.dart';
import 'package:spotter/features/cardio/domain/level_learning.dart';
import 'package:spotter/features/cardio/domain/live_hr.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/zones.dart';
import 'package:spotter/features/cardio/presentation/live_session_screen.dart';

/// The live session screen with a fixed session, zones and heart rate, for the layout test and the goldens.

final liveZones = HrZones.compute(restingHr: 60, maxHr: 190);
final liveNow = DateTime(2026, 11, 9, 8);

/// Warm-up, 6 x (run 1 min / walk 2 min), cool-down.
PlannedSession runWalkSession({
  CardioModality modality = CardioModality.outdoorRun,
  String? title,
}) => PlannedSession(
  week: 1,
  dayOffset: 0,
  weekday: 1,
  type: SessionType.runWalk,
  modality: modality,
  why: 'Test',
  title: title,
  blocks: const [
    StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
    StepBlock([
      SessionStep(StepKind.work, 60, 3, 'run'),
      SessionStep(StepKind.recovery, 120, 2, 'walk'),
    ], reps: 6),
    StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]),
  ],
);

/// A machine session (a level to set): warm-up, 40 min easy, cool-down.
PlannedSession bikeSession() => PlannedSession(
  week: 1,
  dayOffset: 0,
  weekday: 1,
  type: SessionType.recovery,
  modality: CardioModality.bike,
  why: 'Test',
  blocks: const [
    StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
    StepBlock([SessionStep(StepKind.steady, 2400, 2, 'easy')]),
    StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]),
  ],
);

class FakeLiveSession extends LiveSessionController {
  FakeLiveSession(this.initial);
  final LiveSession initial;

  @override
  LiveSession? build() => initial;
}

class FakeLiveHr extends LiveHeartRate {
  FakeLiveHr(this.initial);
  final LiveHrState initial;

  @override
  LiveHrState build() => initial;

  void set(LiveHrState s) => state = s;
}

LiveHrState hrState(double? bpm, {DateTime? now}) {
  if (bpm == null) return const LiveHrState();
  final at = now ?? liveNow;
  return LiveHrState(
    latest: HrReading(at: at, arrivedAt: at, bpm: bpm),
    age: const Duration(seconds: 3),
    stale: false,
    bpm: bpm,
  );
}

/// The screen at the start of a walk step (400 s in: warm-up and the first run are done), with or without a heart rate.
class LiveHarness {
  LiveHarness({
    double? bpm = 142,
    PlannedSession? session,
    this.settings = const CardioSettings(),
    this.db,
    this.elapsed = 400,
    this.levelObservations = const [],
    this.paused = false,
  }) : hr = FakeLiveHr(hrState(bpm)),
       session = session ?? runWalkSession();

  final FakeLiveHr hr;
  final AppDatabase? db;
  final bool paused;
  final List<LevelObservation> levelObservations;
  final PlannedSession session;
  final CardioSettings settings;
  final int elapsed;

  Widget build() {
    final live = LiveSession(
      session: session,
      zones: liveZones,
      recordId: 1,
      startedAt: liveNow,
      elapsed: elapsed,
      paused: paused,
      level: session.modality == CardioModality.bike ? 6 : null,
    );
    return ProviderScope(
      overrides: [
        liveSessionProvider.overrideWith(() => FakeLiveSession(live)),
        liveHeartRateProvider.overrideWith(() => hr),
        levelTableProvider.overrideWithValue(LevelTable(levelObservations)),
        if (db == null)
          currentCardioSettingsProvider.overrideWithValue(settings)
        else
          databaseProvider.overrideWithValue(db!),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const LiveSessionScreen(),
      ),
    );
  }

  /// A level observation that makes "Level 7 suggested" appear for the bike session.
  static List<LevelObservation> suggestsLevel7() => [
    for (var i = 0; i < 2; i++)
      LevelObservation(
        modality: CardioModality.bike,
        level: 7,
        avgHr: (liveZones.zone(2).low + liveZones.zone(2).high) / 2,
        date: DateTime(2026, 10, 1 + i),
        minutes: 12,
      ),
  ];
}

/// A phone screen of [logical] size (with the safe-area insets of a real iPhone of that size) at [dpr].
void useScreen(WidgetTester tester, Size logical, {double dpr = 1}) {
  final landscape = logical.width > logical.height;
  final short =
      (landscape ? logical.height : logical.width) <=
      375; // iPhone SE class: no notch
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = logical * dpr;
  final top = landscape ? 0.0 : (short ? 20.0 : 47.0);
  final bottom = short ? 0.0 : (landscape ? 21.0 : 34.0);
  final side = landscape && !short ? 47.0 : 0.0;
  final pad = FakeViewPadding(
    left: side * dpr,
    right: side * dpr,
    top: top * dpr,
    bottom: bottom * dpr,
  );
  tester.view.padding = pad;
  tester.view.viewPadding = pad;
  addTearDown(tester.view.reset);
}

/// Records what the screen asks of the system's preferred orientations (the channel does not exist in a widget test).
List<List<String>> recordOrientations(WidgetTester tester) {
  final calls = <List<String>>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        calls.add([
          for (final o in call.arguments as List<dynamic>) o as String,
        ]);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return calls;
}

AppDatabase memoryDb() => AppDatabase(NativeDatabase.memory());

/// Lets the animations of the screen (all under half a second) run out, one frame at a time.
Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 12,
  Duration step = const Duration(milliseconds: 60),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}
