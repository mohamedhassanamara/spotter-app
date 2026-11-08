
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/features/cardio/data/watch_session_controller.dart';
import 'package:spotter/features/cardio/data/watch_session_service.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/watch_link.dart';
import 'package:spotter/features/cardio/domain/watch_messages.dart';
import 'package:spotter/features/cardio/domain/zones.dart';

PlannedSession _session() => PlannedSession(
      week: 1, dayOffset: 0, weekday: 1, type: SessionType.runWalk, modality: CardioModality.treadmill, ladderStep: 2, why: 'x',
      blocks: const [StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]), StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')])],
    );

void main() {
  late DateTime now;
  late FakeWatchSessionService fake;
  late ProviderContainer c;
  final zones = HrZones.compute(restingHr: 60, maxHr: 190);

  WatchState state(String sid, double elapsed, {WatchPhase phase = WatchPhase.running, double? hr}) => WatchState(
      sid: sid, phase: phase, elapsed: elapsed, stepIndex: 0, hr: hr, hrAtMs: hr == null ? null : now.millisecondsSinceEpoch.toDouble(), sentAtMs: now.millisecondsSinceEpoch.toDouble());

  setUp(() {
    now = DateTime(2026, 11, 20, 7);
    fake = FakeWatchSessionService(statusValue: const WatchStatus(supported: true, paired: true, appInstalled: true, reachable: true));
    c = ProviderContainer(overrides: [watchSessionServiceProvider.overrideWithValue(fake), clockProvider.overrideWithValue(() => now)]);
    addTearDown(c.dispose);
  });

  Future<void> pump() => Future<void>.delayed(Duration.zero);

  test('begin sends the plan and waits for the Watch; its first message makes the link live and feeds the heart rate', () async {
    final w = c.read(watchSessionProvider.notifier);
    expect(await w.begin(sid: 's1', session: _session(), zones: zones), isTrue);
    expect(fake.starts.single['id'], 's1');
    expect(c.read(watchSessionProvider).link, WatchLinkState.connecting);
    fake.emit(WatchStateEvent(state('s1', 3, hr: 128), 'mirror'));
    await pump();
    final info = c.read(watchSessionProvider);
    expect(info.link, WatchLinkState.live);
    expect(info.latest?.hr, 128);
    expect(w.samples.single.bpm, 128);
  });

  test('messages of another session are ignored', () async {
    final w = c.read(watchSessionProvider.notifier);
    await w.begin(sid: 's1', session: _session(), zones: zones);
    fake.emit(WatchStateEvent(state('other', 3, hr: 99), 'wc'));
    await pump();
    expect(c.read(watchSessionProvider).link, WatchLinkState.connecting);
  });

  test('Continue on phone only drops the session on the Watch and stops following', () async {
    final w = c.read(watchSessionProvider.notifier);
    await w.begin(sid: 's1', session: _session(), zones: zones);
    w.continuePhoneOnly();
    expect(fake.sent, contains(WatchCommand.discard));
    final info = c.read(watchSessionProvider);
    expect(info.phoneOnly, isTrue);
    expect(info.active, isFalse);
  });

  test('the Watch ending the session is reported once as "ended by the Watch"', () async {
    final w = c.read(watchSessionProvider.notifier);
    await w.begin(sid: 's1', session: _session(), zones: zones);
    fake.emit(WatchStateEvent(state('s1', 100), 'mirror'));
    await pump();
    expect(c.read(watchSessionProvider).endedByWatch, isFalse);
    fake.emit(WatchStateEvent(state('s1', 120, phase: WatchPhase.ended), 'mirror'));
    await pump();
    expect(c.read(watchSessionProvider).endedByWatch, isTrue);
  });

  test('ending on the phone tells the Watch, waits for "saved", and does not count as ended by the Watch', () async {
    final w = c.read(watchSessionProvider.notifier);
    await w.begin(sid: 's1', session: _session(), zones: zones);
    fake.emit(WatchStateEvent(state('s1', 100), 'mirror'));
    await pump();
    final done = w.endAndWait(timeout: const Duration(seconds: 2));
    await pump();
    expect(fake.sent, contains(WatchCommand.end));
    fake.emit(WatchStateEvent(state('s1', 101, phase: WatchPhase.ended), 'mirror'));
    fake.emit(WatchStateEvent(state('s1', 101, phase: WatchPhase.saved), 'mirror'));
    await done;
    expect(c.read(watchSessionProvider).endedByWatch, isFalse);
    expect(c.read(watchSessionProvider).active, isFalse);
  });

  test('ending without a live link does not wait', () async {
    final w = c.read(watchSessionProvider.notifier);
    await w.begin(sid: 's1', session: _session(), zones: zones);
    final sw = Stopwatch()..start();
    await w.endAndWait(timeout: const Duration(seconds: 5));
    expect(sw.elapsed, lessThan(const Duration(seconds: 1)));
    expect(fake.sent, contains(WatchCommand.end));
  });

  test('a manual reconnect asks the Watch for the mirror and a snapshot', () async {
    final w = c.read(watchSessionProvider.notifier);
    await w.begin(sid: 's1', session: _session(), zones: zones);
    fake.emit(WatchStateEvent(state('s1', 5), 'mirror'));
    await pump();
    fake.sent.clear();
    w.reconnect();
    expect(fake.sent, containsAll([WatchCommand.mirror, WatchCommand.snapshot]));
    expect(c.read(watchSessionProvider).link, WatchLinkState.reconnecting);
  });
}
