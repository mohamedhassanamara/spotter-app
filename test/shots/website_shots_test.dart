import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/theme/theme_registry.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart' show BiologicalSex;
import 'package:spotter/features/ranks/presentation/rank_up_screen.dart';
import 'package:spotter/features/store/data/store_keys.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/ego_penalty.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';

import 'package:spotter/router.dart';

import '../support/demo_data.dart';
import '../support/fake_cardio.dart';
import 'app_driver.dart';

/// The website's pictures of the app, with the demo data in it. Written only with LOOK=<folder> (see tool/website_art.sh); skipped without.
void main() {
  setUpAll(() async {
    // The rank-up titles are set in the bundled Oxanium.
    final oxanium = FontLoader('Oxanium');
    for (final w in ['SemiBold', 'Bold', 'ExtraBold']) {
      oxanium.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Oxanium-$w.ttf').readAsBytesSync())));
    }
    await oxanium.load();
  });

  final now = DateTime(2026, 12, 9, 17, 41);

  Future<AppDriver> open(WidgetTester tester, {String theme = 'mint_dark', int ego = 0, String? skin, Future<void> Function(AppDatabase db)? more}) => AppDriver.open(
        tester,
        'site',
        at: now,
        health: SampleHealth(now),
        overrides: [cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource(vo2: 52, rhr: 54, hrr: 34, profileValue: CardioProfile(dateOfBirth: DateTime(1995, 5, 4), sex: BiologicalSex.male)))],
        seed: (db, now) async {
          await fillDemo(db, at: now, strength: 1.45);
          final mine = [for (final p in ThemeRegistry.all) 'theme:${p.id}', ?skin, 'cos:headband_classic', 'cos:sneakers', 'cos:belt'];
          for (final id in mine) {
            await db.into(db.ownedItems).insertOnConflictUpdate(OwnedItemsCompanion.insert(itemId: id, acquiredAt: now));
          }
          await db.putSetting(StoreKeys.equippedTheme, theme);
          if (skin != null) await StoreRepository(db).setCosmetic(CosmeticSlot.skin, skin);
          if (ego > 0) await StoreRepository(db).saveEgoPenalty(EgoPenaltyState(points: ego));
          await more?.call(db);
        },
      );

  Future<void> down(AppDriver d, double dy) async {
    await d.tester.drag(find.byType(Scrollable).hitTestable().last, Offset(0, -dy), warnIfMissed: false);
    await d.settle(8);
  }

  final skip = AppDriver.folder == null || !Platform.environment.containsKey('WEBSITE');
  void site(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, body, skip: skip);

  for (final (file, id) in const [
    ('theme-mint', 'mint_dark'), ('theme-ocean', 'ocean'), ('theme-ember', 'ember'), ('theme-volt', 'volt'), ('theme-light', 'clean_light'), //
    ('theme-neon', 'neon_arena'), ('theme-gold', 'gold_standard'), ('theme-midnight', 'midnight_iron'), ('home-aurora', 'aurora'), //
    ('home-eclipse', 'eclipse'), ('home-celestial', 'celestial'),
  ]) {
    site('home $file', (t) async {
      final d = await open(t, theme: id);
      await d.shot(file);
      await d.close();
    });
  }

  site('home below', (t) async {
    final d = await open(t, ego: 4);
    await d.shot('home');
    await down(d, 560);
    await d.shot('home-2');
    await d.tap(const ValueKey('ego-penalty-card'));
    await d.shot('ego-rules');
    d.router.pop();
    await d.settle(8);
    await down(d, 700);
    await d.shot('home-3');
    await d.close();
  });

  site('tabs', (t) async {
    final d = await open(t);
    for (final (what, route, pages) in const [('train', '/train', 2), ('progress', '/progress', 1), ('profile', '/profile', 3), ('cardio', '/cardio', 2)]) {
      await d.go(route);
      await d.shot(what);
      for (var i = 2; i <= pages; i++) {
        await down(d, 600);
        await d.shot('$what-$i');
      }
    }
    await d.go('/progress');
    await d.tap('Volume');
    await d.shot('volume');
    await d.tap('Ranks');
    await d.shot('history');
    await d.tap('Lifts');
    await d.shot('lifts');
    final bench = (await t.runAsync(() => (d.db.select(d.db.exercises)..where((e) => e.name.equals('Barbell Bench Press'))).getSingle()))!.id;
    d.router.push('/exercise/${Uri.encodeComponent(bench)}');
    await d.settle(16);
    await d.tap(const ValueKey('tab-rank'));
    await d.shot('exercise');
    d.router.pop();
    await d.settle(8);
    for (final (what, route, pages) in const [
      ('ladder', '/ladder', 1), ('store', '/store', 2), ('season', '/season', 2), ('achievements', '/achievements', 2), ('card', '/my-card', 1), //
      ('engine', '/cardio/engine', 2), ('inventory', '/inventory', 1),
    ]) {
      await d.push(route);
      await d.shot(what);
      for (var i = 2; i <= pages; i++) {
        await down(d, 600);
        await d.shot('$what-$i');
      }
      d.router.pop();
      await d.settle(8);
    }
    await d.close();
  });

  site('rank up and credits', (t) async {
    final d = await open(t);
    await d.push('/store');
    await d.tap('How to earn');
    await d.shot('how-to-earn');
    d.router.go('/home');
    await d.settle(8);
    unawaited(Navigator.of(rootNavigatorKey.currentContext!).push(MaterialPageRoute<void>(builder: (_) => RankUpScreen(changes: demoRankUps(), onDone: () {}))));
    await d.settle(40);
    await d.shot('rankup');
    await d.close();
  });

  site('logger', (t) async {
    final d = await open(t);
    await down(d, 300);
    await d.tap(find.textContaining('Start '), 30);
    await d.shot('logger');
    for (var i = 0; i < 4; i++) {
      await d.tap(find.byTooltip('Complete set').hitTestable(), 10);
      await d.shot('logger-done-$i');
    }
    final chip = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key! as ValueKey).value}'.startsWith('plate-chip-')).hitTestable();
    if (chip.evaluate().isNotEmpty) {
      await d.tap(chip);
      await d.shot('plates');
    }
    await d.close();
  });
}
