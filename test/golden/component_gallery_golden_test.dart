import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/features/debug/presentation/component_gallery_screen.dart';

import 'golden_helpers.dart';

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('component gallery', (tester) async {
    useIphone(tester, height: 9000);
    await tester.pumpWidget(ProviderScope(child: goldenApp(const ComponentGalleryScreen(staticFrame: true))));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/component_gallery.png'));
  });

  testWidgets('floating tab bar: each tab active', (tester) async {
    useIphone(tester, height: 1200);
    for (var i = 0; i < 5; i++) {
      await tester.pumpWidget(goldenApp(Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FloatingTabBar(currentIndex: i, onSelect: (_) {}, tabs: const [
              TabSpec(TabGlyph.house, 'Home', ValueKey('a')),
              TabSpec(TabGlyph.dumbbell, 'Train', ValueKey('b')),
              TabSpec(TabGlyph.heartPulse, 'Cardio', ValueKey('c')),
              TabSpec(TabGlyph.risingChart, 'Progress', ValueKey('d')),
              TabSpec(TabGlyph.person, 'Profile', ValueKey('e')),
            ]),
          ),
        ),
      )));
      await tester.pump(const Duration(seconds: 1));
      await expectLater(find.byType(FloatingTabBar), matchesGoldenFile('goldens/tab_bar_$i.png'));
    }
  });
}
