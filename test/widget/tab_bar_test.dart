import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/ui/ui.dart';

import '../golden/golden_helpers.dart';

const _tabs = [
  TabSpec(TabGlyph.house, 'Home', ValueKey('a')),
  TabSpec(TabGlyph.dumbbell, 'Train', ValueKey('b')),
  TabSpec(TabGlyph.heartPulse, 'Cardio', ValueKey('c')),
  TabSpec(TabGlyph.risingChart, 'Progress', ValueKey('d')),
  TabSpec(TabGlyph.person, 'Profile', ValueKey('e')),
];

void main() {
  setUpAll(loadGoldenFonts);

  // 375 pt is the narrowest supported iPhone (SE / 8); 393 is the iPhone 17 Pro.
  for (final width in [375.0, 393.0, 430.0]) {
    testWidgets('every tab active at ${width.toInt()} pt: the label and icon fit inside the pill with padding, taps are >= 44 pt', (tester) async {
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = Size(width * 3, 600);
      addTearDown(tester.view.reset);
      for (var i = 0; i < _tabs.length; i++) {
        await tester.pumpWidget(goldenApp(Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(padding: const EdgeInsets.all(16), child: FloatingTabBar(tabs: _tabs, currentIndex: i, onSelect: (_) {})),
          ),
        )));
        await tester.pump(const Duration(seconds: 1));
        final pill = tester.getRect(find.byKey(const ValueKey('tab-pill')));
        final label = tester.getRect(find.text(_tabs[i].label));
        final icon = tester.getRect(find.descendant(of: find.byKey(_tabs[i].key), matching: find.byType(TabIcon)));
        expect(label.right, lessThanOrEqualTo(pill.right - 10), reason: '${_tabs[i].label}: right padding');
        expect(icon.left, greaterThanOrEqualTo(pill.left + 10), reason: '${_tabs[i].label}: left padding');
        expect(tester.getSize(find.text(_tabs[i].label)).height, lessThan(20));
        for (final t in _tabs) {
          expect(tester.getSize(find.byKey(t.key)).width, greaterThanOrEqualTo(44), reason: '${t.label} tap width');
          expect(tester.getSize(find.byKey(t.key)).height, greaterThanOrEqualTo(44));
        }
        expect(tester.takeException(), isNull);
      }
    });
  }
}
