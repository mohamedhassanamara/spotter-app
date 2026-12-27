// The store's purchase flow (confirm → unlock moment → wear it now) and the live theme preview (Home and the logger, in the theme,
// handed back on leaving).
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/core/theme/theme_registry.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/features/store/presentation/appearance_card.dart';
import 'package:spotter/features/store/presentation/store_screen.dart';
import 'package:spotter/features/store/presentation/store_widgets.dart' show ThemeSwatch, formatCredits;
import 'package:spotter/features/store/presentation/theme_preview_screen.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime(2026, 12, 14, 12);

  setUpAll(() {
    final ids = (jsonDecode(File('assets/themes/index.json').readAsStringSync()) as List<dynamic>).cast<String>();
    ThemeRegistry.debugSet([for (final id in ids) ThemePack.parse(File('assets/themes/$id.json').readAsStringSync())]);
  });
  tearDown(() => ActiveTheme.equip(ThemePack.mintDark));

  Future<void> settle(WidgetTester tester, [int n = 12]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Widget app(AppDatabase db, Widget home) => ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => now),
        ],
        child: MaterialApp(theme: buildAppTheme(), home: home),
      );

  testWidgets('buying Spotter gear: confirm sheet, unlock moment, wear it now', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    final store = StoreRepository(db);
    await tester.runAsync(() => store.credits.debugAdjustTo(500, now));
    await tester.pumpWidget(app(db, const StoreScreen()));
    await settle(tester);
    expect(find.byKey(const ValueKey('store-screen')), findsOneWidget);

    final cap = StoreCatalog.cosmetics.firstWhere((c) => c.id == 'cos:shaker');
    final card = find.byKey(ValueKey('store-item-${cap.id}'));
    await tester.tap(find.byKey(const ValueKey('store-tab-gear')));
    await settle(tester);
    await tester.scrollUntilVisible(card, 300, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(card);
    await tester.pump();
    await tester.tap(card);
    await settle(tester);
    expect(find.byKey(const ValueKey('purchase-confirm')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('purchase-confirm')));
    await settle(tester, 25); // the coins fly, then the choice appears
    expect(find.byKey(const ValueKey('unlock-moment')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('unlock-equip')));
    await settle(tester);

    expect(await tester.runAsync(store.owned), contains(cap.id));
    expect(await tester.runAsync(store.credits.balance), 500 - cap.price);
    expect((await tester.runAsync(() => store.watchCosmetics().first))![CosmeticSlot.hand], cap.id);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await tester.runAsync(db.close);
  });

  testWidgets('not enough credits: no buy button, nothing spent', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    final store = StoreRepository(db);
    await tester.runAsync(() => store.credits.debugAdjustTo(10, now));
    await tester.pumpWidget(app(db, const StoreScreen()));
    await settle(tester);
    final card = find.byKey(const ValueKey('store-item-cos:shaker'));
    await tester.tap(find.byKey(const ValueKey('store-tab-gear')));
    await settle(tester);
    await tester.scrollUntilVisible(card, 300, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(card);
    await tester.pump();
    await tester.tap(card);
    await settle(tester);
    expect(find.byKey(const ValueKey('purchase-confirm')), findsNothing);
    expect(find.text('Still needed'), findsOneWidget);
    expect(await tester.runAsync(store.credits.balance), 10);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await tester.runAsync(db.close);
  });

  testWidgets('theme preview: Home and the logger in the theme, Buy offered, the equipped theme back on leaving', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(app(db, const ThemePreviewScreen(themeId: 'neon_arena')));
    await settle(tester);
    expect(ActiveTheme.pack.id, 'neon_arena', reason: 'the app is drawn in the previewed theme');
    expect(ActiveTheme.equipped.id, 'mint_dark', reason: 'previewing does not equip');
    expect(find.byKey(const ValueKey('preview-buy')), findsOneWidget);
    expect(find.text('Buy for ${formatCredits(StoreCatalog.premiumThemePrice)}'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('preview-tab-logger')));
    await settle(tester, 20);
    expect(find.byType(LoggerPreview), findsOneWidget);
    expect(find.text('Preview workout'), findsWidgets, reason: 'the real logger on a demo workout');
    expect(await tester.runAsync(() => db.select(db.sessions).get()), isEmpty, reason: "the demo never touches the lifter's data");

    await tester.pumpWidget(const SizedBox());
    await settle(tester, 4);
    expect(ActiveTheme.pack.id, 'mint_dark');
    await tester.runAsync(db.close);
  });

  testWidgets('theme swatches fit at the store size and the Settings size', (tester) async {
    for (final size in [const Size(92, 90), const Size(170, 120)]) {
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: Wrap(children: [
            for (final p in ThemeRegistry.all) SizedBox(width: size.width, child: ThemeSwatch(pack: p, height: size.height)),
          ]),
        ),
      ));
      expect(tester.takeException(), isNull, reason: 'no overflow at $size');
    }
  });

  testWidgets('AppearanceCard shows default and owned themes, not unclaimed free-unlock themes', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    final store = StoreRepository(db);
    await tester.runAsync(() => store.credits.debugAdjustTo(500, now));
    await tester.runAsync(() => store.buyUnlock(StoreCatalog.themeItem(ThemeRegistry.byId('ocean')), at: now));
    await tester.pumpWidget(app(db, const Scaffold(body: AppearanceCard())));
    await settle(tester);

    expect(find.byKey(const ValueKey('appearance-mint_dark')), findsOneWidget);
    expect(find.byKey(const ValueKey('appearance-ocean')), findsOneWidget);
    expect(find.byKey(const ValueKey('appearance-steel_champion')), findsNothing);
    expect(find.byKey(const ValueKey('appearance-apex')), findsNothing);

    await tester.runAsync(() => store.buyUnlock(StoreCatalog.themeItem(ThemeRegistry.byId('steel_champion')), at: now));
    await settle(tester);
    expect(find.byKey(const ValueKey('appearance-steel_champion')), findsOneWidget);
    expect(find.byKey(const ValueKey('appearance-apex')), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await tester.runAsync(db.close);
  });
}
