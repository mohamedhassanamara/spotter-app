import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/gamification/presentation/fire_streak.dart';
import 'package:spotter/core/ui/ui.dart';

void main() {
  testWidgets('the flame ticks the streak up and reports when the show is over', (tester) async {
    var over = 0;
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: Scaffold(body: FireStreak(from: 4, to: 5, onDone: () => over++))));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('4'), findsOneWidget);
    expect(find.text('day streak'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('5'), findsOneWidget);
    expect(find.text('day streak'), findsOneWidget);
    expect(over, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(over, 1);
  });

  testWidgets('Reduce Motion: the final state at once', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(data: const MediaQueryData(disableAnimations: true), child: Scaffold(body: FireStreak(from: 4, to: 5))),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('5'), findsOneWidget);
    expect(find.text('day streak'), findsOneWidget);
  });
}
