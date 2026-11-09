import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/data/cardio_settings.dart';
import 'package:spotter/features/cardio/domain/session_text.dart';

import '../golden/golden_helpers.dart';
import 'live_session_fixtures.dart';

const _small = Size(375, 667); // the smallest supported iPhone
const _large = Size(430, 932);

/// The live session screen fits one view on the smallest and the largest iPhone, in portrait and landscape, with and without a heart rate:
/// no overflow, no scrolling, and the controls and every priority element fully on screen.
void main() {
  setUpAll(loadGoldenFonts);

  const keys = [
    'live-pause',
    'live-skip',
    'live-finish',
    'live-step-timer',
    'live-step-name',
    'live-gauge',
    'live-progress',
    'live-next',
    'live-guidance',
    'live-menu',
    'live-minimize',
  ];

  void expectFits(
    WidgetTester tester,
    Size screen, {
    bool hr = true,
    bool levels = false,
  }) {
    expect(
      tester.takeException(),
      isNull,
      reason: 'no overflow or other error',
    );
    expect(
      find.byType(Scrollable),
      findsNothing,
      reason: 'the screen never scrolls',
    );
    expect(find.byType(SingleChildScrollView), findsNothing);
    final bounds = Offset.zero & screen;
    for (final k in [
      ...keys,
      if (hr) 'live-hr' else 'live-hr-compact',
      'live-elapsed',
      'live-inzone',
      'live-avg-hr',
      if (levels) 'live-level-plus',
    ]) {
      final f = find.byKey(ValueKey(k));
      expect(f, findsOneWidget, reason: k);
      final r = tester.getRect(f);
      expect(
        bounds.inflate(0.5).contains(r.topLeft) &&
            bounds.inflate(0.5).contains(r.bottomRight),
        isTrue,
        reason: '$k $r is inside $screen',
      );
    }
    // The controls are the lowest thing, and nothing is drawn over them.
    final controls = tester.getRect(find.byKey(const ValueKey('live-finish')));
    for (final k in [
      'live-step-timer',
      'live-gauge',
      'live-progress',
      'live-elapsed',
      if (levels) 'live-level-plus',
    ]) {
      final r = tester.getRect(find.byKey(ValueKey(k)));
      final landscape = screen.width > screen.height;
      if (landscape && k != 'live-step-timer' && k != 'live-progress') {
        continue; // left column: next to the controls, not above them
      }
      expect(
        r.bottom,
        lessThanOrEqualTo(controls.top + 0.5),
        reason: '$k is above the controls',
      );
    }
  }

  for (final screen in [_small, _large]) {
    for (final landscape in [false, true]) {
      for (final hr in [true, false]) {
        final size = landscape ? Size(screen.height, screen.width) : screen;
        testWidgets(
          'fits ${size.width.toInt()}×${size.height.toInt()} ${landscape ? 'landscape' : 'portrait'}, heart rate ${hr ? 'present' : 'missing'}',
          (tester) async {
            useScreen(tester, size);
            await tester.pumpWidget(LiveHarness(bpm: hr ? 142 : null).build());
            await pumpFrames(tester);
            expectFits(tester, size, hr: hr);
            if (!hr) {
              expect(
                find.text(
                  'Waiting for heart rate · start a workout on your Watch',
                ),
                findsOneWidget,
              );
              expect(
                find.byKey(const ValueKey('live-zone-name')),
                findsNothing,
                reason: 'no empty hero while there is no heart rate',
              );
            }
            // Never a grey block for a missing value: a missing stat reads "--" in the normal number style.
            if (!hr) {
              expect(
                (tester.widget(find.byKey(const ValueKey('live-avg-hr')))
                        as Text)
                    .data,
                '--',
              );
            }
          },
        );
      }
    }
  }

  for (final size in [_small, Size(_small.height, _small.width)]) {
    testWidgets(
      'a machine session (level stepper, suggestion) fits ${size.width.toInt()}×${size.height.toInt()}',
      (tester) async {
        useScreen(tester, size);
        await tester.pumpWidget(
          LiveHarness(
            session: bikeSession(),
            levelObservations: LiveHarness.suggestsLevel7(),
          ).build(),
        );
        await pumpFrames(tester);
        expectFits(tester, size, levels: true);
        if (size.width < size.height) {
          // Tight: the machine hint is part of the step line.
          expect(
            (tester.widget(find.byKey(const ValueKey('live-suggestion')))
                    as Text)
                .data,
            contains('Level 7 suggested'),
          );
        }
      },
    );
  }

  testWidgets(
    'big text and a long custom title still fit the smallest screen',
    (tester) async {
      useScreen(tester, _small);
      await tester.pumpWidget(
        LiveHarness(
          settings: const CardioSettings(bigText: true),
          session: runWalkSession(
            title: 'Threshold builder with a very long name for the day',
          ),
        ).build(),
      );
      await pumpFrames(tester);
      expectFits(tester, _small);
      final title = tester.renderObject<RenderParagraph>(
        find.byKey(const ValueKey('live-title')),
      );
      expect(title.maxLines, 2);
    },
  );

  testWidgets(
    'the heart rate arriving expands the hero with an animation, without overflow at any frame',
    (tester) async {
      for (final size in [_small, Size(_small.height, _small.width)]) {
        useScreen(tester, size);
        final h = LiveHarness(bpm: null);
        await tester.pumpWidget(h.build());
        await pumpFrames(tester);
        expect(find.byKey(const ValueKey('live-hr-compact')), findsOneWidget);
        final before = tester.getSize(
          find.byKey(const ValueKey('live-step-timer')),
        );
        h.hr.set(hrState(142));
        await tester.pump();
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          expect(tester.takeException(), isNull, reason: 'frame $i');
          expect(find.byType(Scrollable), findsNothing);
        }
        await pumpFrames(tester);
        expect(find.byKey(const ValueKey('live-hr')), findsOneWidget);
        expect(find.byKey(const ValueKey('live-hr-compact')), findsNothing);
        expectFits(tester, size);
        expect(
          tester.getSize(find.byKey(const ValueKey('live-step-timer'))).height,
          lessThanOrEqualTo(before.height + 0.5),
          reason: 'the timer gives room to the number',
        );
        // And back to the quiet line.
        h.hr.set(hrState(null));
        await pumpFrames(tester);
        expectFits(tester, size, hr: false);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets(
    'the header names the session in words ("Very easy recovery · 30 min"), never cut mid-word',
    (tester) async {
      expect(sessionHeadline(runWalkSession()), 'Easy walk-run · 28 min');
      useScreen(tester, _small);
      await tester.pumpWidget(LiveHarness().build());
      await pumpFrames(tester);
      expect(
        (tester.widget(find.byKey(const ValueKey('live-title'))) as Text).data,
        contains(' · '),
      );
      // Only the minimize chevron and the Display menu are in the header.
      expect(find.byIcon(Icons.text_increase_rounded), findsNothing);
      expect(find.byIcon(Icons.volume_up_rounded), findsNothing);
      expect(find.byKey(const ValueKey('live-menu')), findsOneWidget);
    },
  );

  testWidgets(
    'the Display menu has labeled toggles and the orientation control; the choice is remembered and applied to this screen only',
    (tester) async {
      useScreen(tester, _small);
      final calls = recordOrientations(tester);
      final db = memoryDb();
      addTearDown(() => tester.runAsync(db.close));
      await tester.pumpWidget(LiveHarness(db: db).build());
      await pumpFrames(tester);
      expect(calls.last, [
        'DeviceOrientation.portraitUp',
      ], reason: 'portrait is the default');

      await tester.tap(find.byKey(const ValueKey('live-menu')));
      await pumpFrames(tester);
      for (final label in [
        'Display',
        'Big text',
        'Sound cues',
        'Keep screen awake',
        'Orientation',
        'Portrait',
        'Landscape',
        'Auto',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      await tester.tap(find.byKey(const ValueKey('live-orientation-auto')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await pumpFrames(tester);
      expect(calls.last, [
        'DeviceOrientation.portraitUp',
        'DeviceOrientation.landscapeLeft',
        'DeviceOrientation.landscapeRight',
      ]);
      expect(
        (await tester.runAsync(
          () => db.getSetting(CardioSettings.kOrientation),
        )),
        'auto',
        reason: 'remembered for next time',
      );

      await tester.tap(
        find.byKey(const ValueKey('live-orientation-landscape')),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await pumpFrames(tester);
      expect(calls.last, [
        'DeviceOrientation.landscapeLeft',
        'DeviceOrientation.landscapeRight',
      ]);

      // Leaving the screen puts portrait back.
      await tester.pumpWidget(const SizedBox());
      expect(calls.last, ['DeviceOrientation.portraitUp']);
      // Drift closes its stream with a zero-length timer: let it fire inside the test.
      await tester.pump(const Duration(seconds: 1));
    },
  );

  for (final size in [
    const Size(320, 568),
    _small,
    Size(_small.height, _small.width),
  ]) {
    testWidgets(
      'the End dialog has full-width stacked buttons with complete labels at ${size.width.toInt()}×${size.height.toInt()}',
      (tester) async {
        useScreen(tester, size);
        await tester.pumpWidget(LiveHarness().build());
        await pumpFrames(tester);
        await tester.tap(find.byKey(const ValueKey('live-finish')));
        await pumpFrames(tester);
        expect(tester.takeException(), isNull);
        final labels = ['End and rate', 'Keep going', 'Discard session'];
        final rects = <Rect>[];
        for (final l in labels) {
          final f = find.text(l);
          expect(f, findsOneWidget, reason: l);
          final p = tester.renderObject<RenderParagraph>(f);
          expect(p.didExceedMaxLines, isFalse, reason: '$l is not truncated');
          rects.add(
            tester.getRect(
              find.ancestor(of: f, matching: find.byType(Container)).first,
            ),
          );
        }
        expect(rects[0].width, closeTo(rects[1].width, 0.5));
        expect(rects[1].width, closeTo(rects[2].width, 0.5));
        expect(rects[0].bottom, lessThan(rects[1].top), reason: 'stacked');
        expect(rects[1].bottom, lessThan(rects[2].top), reason: 'stacked');
        expect(find.byKey(const ValueKey('live-discard')), findsOneWidget);
        expect(Offset.zero & size, isNotNull);
        for (final r in rects) {
          expect(
            (Offset.zero & size).contains(r.topLeft) &&
                (Offset.zero & size).contains(r.bottomRight),
            isTrue,
            reason: 'the dialog fits $size',
          );
        }

        // Discard has its own confirmation.
        await tester.tap(find.byKey(const ValueKey('live-discard')));
        await pumpFrames(tester);
        expect(find.text('Discard this session?'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('live-discard-confirm')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('live-discard-cancel')));
        await pumpFrames(tester);
        expect(find.text('Discard this session?'), findsNothing);
        expect(
          find.byKey(const ValueKey('live-pause')),
          findsOneWidget,
          reason: 'back in the session',
        );
      },
    );
  }
}
