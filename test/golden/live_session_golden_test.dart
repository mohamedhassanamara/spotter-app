import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widget/live_session_fixtures.dart';
import 'golden_helpers.dart';

/// The live session screen on the smallest supported iPhone (375×667): portrait and landscape, with a heart rate in the zone.
///
/// `flutter test --update-goldens test/golden/live_session_golden_test.dart` rewrites the goldens. With `--dart-define=SHOTS_DIR=<folder>`
/// the last group also saves the screenshots of the states (portrait with and without heart rate, landscape, small screen, End dialog).
void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('live session, portrait', (tester) async {
    useScreen(tester, const Size(375, 667), dpr: 2);
    await tester.pumpWidget(
      LiveHarness(
        session: bikeSession(),
        levelObservations: LiveHarness.suggestsLevel7(),
      ).build(),
    );
    await pumpFrames(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/live_session_portrait.png'),
    );
  });

  testWidgets('live session, landscape', (tester) async {
    useScreen(tester, const Size(667, 375), dpr: 2);
    await tester.pumpWidget(
      LiveHarness(
        session: bikeSession(),
        levelObservations: LiveHarness.suggestsLevel7(),
      ).build(),
    );
    await pumpFrames(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/live_session_landscape.png'),
    );
  });

  const shotsDir = String.fromEnvironment('SHOTS_DIR');

  Future<void> shot(WidgetTester tester, String name) async {
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final physical = view.size * tester.view.devicePixelRatio;
    await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & physical, pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(shotsDir).createSync(recursive: true);
      File('$shotsDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  group(
    'screenshots',
    skip: shotsDir.isEmpty
        ? 'set --dart-define=SHOTS_DIR to save screenshots'
        : false,
    () {
      Future<void> screen(
        WidgetTester tester,
        Size size,
        LiveHarness h,
        String name, {
        Future<void> Function()? then,
      }) async {
        useScreen(tester, size, dpr: 3);
        await tester.pumpWidget(h.build());
        await pumpFrames(tester);
        if (then != null) await then();
        await shot(tester, name);
      }

      testWidgets(
        'portrait with heart rate',
        (tester) => screen(
          tester,
          const Size(430, 932),
          LiveHarness(),
          '1-portrait-with-hr',
        ),
      );
      testWidgets(
        'portrait without heart rate',
        (tester) => screen(
          tester,
          const Size(430, 932),
          LiveHarness(bpm: null),
          '2-portrait-without-hr',
        ),
      );
      testWidgets(
        'landscape',
        (tester) =>
            screen(tester, const Size(844, 390), LiveHarness(), '3-landscape'),
      );
      testWidgets(
        'smallest iPhone',
        (tester) => screen(
          tester,
          const Size(375, 667),
          LiveHarness(
            session: bikeSession(),
            levelObservations: LiveHarness.suggestsLevel7(),
          ),
          '4-small-screen',
        ),
      );
      testWidgets(
        'small screen without heart rate',
        (tester) => screen(
          tester,
          const Size(375, 667),
          LiveHarness(bpm: null),
          '4b-small-screen-without-hr',
        ),
      );
      testWidgets('End dialog', (tester) async {
        await screen(
          tester,
          const Size(390, 844),
          LiveHarness(),
          '5-end-dialog',
          then: () async {
            await tester.tap(find.byKey(const ValueKey('live-finish')));
            await pumpFrames(tester);
          },
        );
      });
      testWidgets('Display menu', (tester) async {
        await screen(
          tester,
          const Size(390, 844),
          LiveHarness(),
          '6-display-menu',
          then: () async {
            await tester.tap(find.byKey(const ValueKey('live-menu')));
            await pumpFrames(tester, frames: 16);
          },
        );
      });
    },
  );
}
