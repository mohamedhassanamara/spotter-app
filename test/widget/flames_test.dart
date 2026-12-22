import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/core/ui/particles.dart';
import 'package:spotter/features/debug/presentation/animation_lab_screen.dart';
import 'package:spotter/features/gamification/presentation/flames/flame.dart';

void main() {
  final theme = buildAppTheme();
  Widget app(Widget child, {bool still = false}) => MaterialApp(
        theme: theme,
        home: Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: still), child: Scaffold(body: child))),
      );

  group('the fire', () {
    test('it catches, flares at once when the number ticks, and settles', () {
      final f = FlameController(lit: false)..light();
      f.step(0.016);
      expect(f.ignite, inExclusiveRange(0, 0.2));
      for (var i = 0; i < 125; i++) {
        f.step(0.016);
      }
      expect(f.ignite, 1);
      expect(f.flare, 0);
      f.surge();
      for (var i = 0; i < 6; i++) {
        f.step(0.016);
      }
      expect(f.flare, greaterThan(0.6), reason: 'up within 0.1 s');
      for (var i = 0; i < 250; i++) {
        f.step(0.016);
      }
      expect(f.flare, lessThan(0.02), reason: 'calm again within 4 s');
    });

    test('put out while it is catching, it turns around from where it is', () {
      final f = FlameController(lit: false)..light();
      for (var i = 0; i < 10; i++) {
        f.step(0.016);
      }
      final at = f.ignite;
      f.putOut();
      f.step(0.016);
      expect(f.ignite, lessThan(at));
      expect(f.ignite, greaterThan(at * 0.7), reason: 'no jump');
    });

    test('its noise does not repeat', () {
      final seen = {for (var i = 0; i < 400; i++) noise1(i * 1.0).toStringAsFixed(6)};
      expect(seen.length, greaterThan(395));
      for (var x = 0.0; x < 20; x += 0.01) {
        expect((noise1(x + 0.01) - noise1(x)).abs(), lessThan(0.05), reason: 'and never jumps');
      }
    });
  });

  for (final s in FlameStyle.values) {
    testWidgets('${s.title}: burns with motion, stands still under Reduce Motion', (tester) async {
      final fire = FlameController();
      addTearDown(fire.dispose);
      await tester.pumpWidget(app(StreakFlame(style: s, height: 32, controller: fire)));
      final t0 = fire.time;
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(fire.time, greaterThan(t0));

      await tester.pumpWidget(app(StreakFlame(style: s, height: 32, controller: fire), still: true));
      await tester.pumpAndSettle();
      final still = fire.time;
      expect(fire.ignite, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(fire.time, still);
      expect(tester.takeException(), isNull);
    });
  }

  group('particles', () {
    const spec = ParticleSpec(colors: [Colors.white], life: (0.5, 1), speed: (100, 100), angle: (0, 0), gravity: 200);

    test('the pool never grows, and empties by itself', () {
      final p = ParticlePool(capacity: 20, seed: 1)..emit(spec, Offset.zero, count: 50);
      expect(p.alive, 20);
      for (var i = 0; i < 70; i++) {
        p.step(0.016);
      }
      expect(p.isEmpty, isTrue);
    });

    testWidgets('a burst stops its ticker when the last piece is gone; none at all under Reduce Motion', (tester) async {
      Widget burst(int? n, {bool still = false}) => app(ParticleBurst(trigger: n, spec: spec, child: const SizedBox(width: 100, height: 100)), still: still);
      await tester.pumpWidget(burst(null));
      await tester.pumpWidget(burst(1));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(burst(1, still: true));
      await tester.pumpWidget(burst(2, still: true));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('the Animation lab: every flame opens, ticks and lights again', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: theme, home: const AnimationLabScreen()));
    for (final k in ['lab-B', 'lab-C', 'lab-A']) {
      await tester.tap(find.byKey(ValueKey(k)));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('lab-tick')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const ValueKey('lab-again')));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('lab-confetti')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
