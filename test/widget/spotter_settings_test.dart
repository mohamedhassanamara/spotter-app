// Settings → Spotter: text only (no voice options at all); Spotter over a screen without a Material.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/companion/domain/companion.dart';
import 'package:spotter/features/companion/presentation/spotter_reaction.dart';
import 'package:spotter/features/companion/presentation/spotter_settings_card.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<void> settle(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('Spotter is text only: no sound, speaker, voice or volume options', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(theme: buildAppTheme(), home: const Scaffold(body: SingleChildScrollView(child: SpotterSettingsCard()))),
    ));
    await settle(tester);
    expect(find.byKey(const ValueKey('spotter-enabled')), findsOneWidget);
    expect(find.byKey(const ValueKey('spotter-frequency')), findsOneWidget);
    for (final k in ['spotter-voice', 'spotter-speaker', 'spotter-voice-choice', 'spotter-volume']) {
      expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
    }
    expect(find.text('Sound'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await tester.runAsync(db.close);
  });

  testWidgets('Spotter over a screen without a Material behind it: no yellow "missing Material" underline', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      // As on the rank screens: laid over the screen in a Stack, outside its Scaffold.
      child: MaterialApp(
        theme: buildAppTheme(),
        home: const Stack(children: [
          Positioned(top: 40, left: 0, right: 0, child: SpotterReaction(event: CompanionEvent.afterCongrats, values: {'sets': '12'}, size: 52)),
        ]),
      ),
    ));
    await settle(tester, 12);
    final text = find.descendant(of: find.byKey(const ValueKey('spotter-bubble')), matching: find.byType(RichText));
    expect(text, findsWidgets);
    for (final e in text.evaluate()) {
      final style = (e.widget as RichText).text.style;
      expect(style?.decoration, isNot(TextDecoration.underline));
      expect(style?.decorationColor, isNot(const Color(0xFFFFFF00)));
    }
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await tester.runAsync(db.close);
  });
}
