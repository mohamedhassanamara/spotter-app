// Settings → Spotter: the Sound switch turns Spotter's voice off (bubble only) and hides the voice options.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/companion/application/companion_controller.dart';
import 'package:spotter/features/companion/data/voice.dart';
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

  testWidgets('Sound off: no voice options, saved, and Spotter stays silent', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final voice = FakeVoiceService();
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), voiceServiceProvider.overrideWithValue(voice)],
      child: MaterialApp(theme: buildAppTheme(), home: const Scaffold(body: SingleChildScrollView(child: SpotterSettingsCard()))),
    ));
    await settle(tester);
    expect(find.text('Sound'), findsOneWidget);
    expect(find.byKey(const ValueKey('spotter-voice-choice')), findsOneWidget);
    expect(find.byKey(const ValueKey('spotter-volume')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('spotter-voice')));
    await settle(tester);
    expect(find.byKey(const ValueKey('spotter-voice-choice')), findsNothing);
    expect(find.byKey(const ValueKey('spotter-speaker')), findsNothing);
    expect(find.byKey(const ValueKey('spotter-volume')), findsNothing);
    expect(find.textContaining('never a sound'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(SpotterSettingsCard)));
    expect(container.read(currentCompanionSettingsProvider).voiceOn, isFalse);

    await tester.tap(find.byKey(const ValueKey('spotter-voice')));
    await settle(tester);
    expect(find.byKey(const ValueKey('spotter-voice-choice')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await tester.runAsync(db.close);
  });

  testWidgets('Spotter over a screen without a Material behind it: no yellow "missing Material" underline', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), voiceServiceProvider.overrideWithValue(FakeVoiceService())],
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
