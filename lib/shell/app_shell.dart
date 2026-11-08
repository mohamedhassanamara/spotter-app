import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/ui/ui.dart';
import 'live_workout_bar.dart';

/// The tab shell: the page behind, the live workout bar and the floating tab bar on top of it. The body extends behind the bars, so
/// content scrolls under them; `MediaQuery.paddingOf(context).bottom` inside a tab is the height to keep clear.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const tabs = [
    TabSpec(TabGlyph.house, 'Home', ValueKey('tab-home')),
    TabSpec(TabGlyph.dumbbell, 'Train', ValueKey('tab-train')),
    TabSpec(TabGlyph.heartPulse, 'Cardio', ValueKey('tab-cardio')),
    TabSpec(TabGlyph.risingChart, 'Progress', ValueKey('tab-progress')),
    TabSpec(TabGlyph.person, 'Profile', ValueKey('tab-profile')),
  ];

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, math.max(12, safeBottom - 10)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const LiveWorkoutBar(),
          FloatingTabBar(
            tabs: tabs,
            currentIndex: shell.currentIndex,
            onSelect: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          ),
        ]),
      ),
    );
  }
}
