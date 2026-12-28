import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotter/app.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/store/data/app_icon.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_keys.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/features/store/presentation/app_icon_cards.dart';

import '../shots/app_driver.dart';
import '../support/demo_data.dart';

/// The app icon that follows the overall rank: which one, when, and that every picture and every native entry is there.
void main() {
  Finder key(String k) => find.byKey(ValueKey(k));
  final names = [for (final s in const [StoreCatalog.iconPlate, StoreCatalog.iconDumbbell, StoreCatalog.iconBar]) for (final t in Tier.values) AppIcons.nameFor(s, t)];

  test('which icon: the set at the rank, Spotter\'s own when unranked or picked, the bought ones only when owned', () {
    expect(AppIcons.nameFor(StoreCatalog.iconPlate, Tier.gold), 'plate_gold');
    expect(AppIcons.nameFor(StoreCatalog.iconBar, Tier.immortal), 'bar_immortal');
    expect(AppIcons.nameFor(StoreCatalog.iconBar, null), AppIcons.main);
    expect(AppIcons.nameFor(StoreCatalog.iconSpotter, Tier.iron), AppIcons.main);
    expect(AppIcons.chosen(null, const {}), StoreCatalog.iconPlate, reason: 'free, and on from the start');
    expect(AppIcons.chosen(StoreCatalog.iconBar, const {}), StoreCatalog.iconPlate, reason: 'not bought');
    expect(AppIcons.chosen(StoreCatalog.iconBar, const {StoreCatalog.iconBar}), StoreCatalog.iconBar);
    expect(AppIcons.chosen(StoreCatalog.iconDumbbell, const {StoreCatalog.iconBar}), StoreCatalog.iconPlate);
    expect(StoreCatalog.byId(StoreCatalog.iconDumbbell, const [])!.price, 1600);
    expect(AppIcons.chosen(StoreCatalog.iconSpotter, const {}), StoreCatalog.iconSpotter);
  });

  test('every icon is in the app, on iPhone and on Android', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(File(AppIcons.asset(AppIcons.main)).existsSync(), isTrue);
    for (final n in names) {
      expect(File(AppIcons.asset(n)).existsSync(), isTrue, reason: n);
      final native = 'Icon${n.split('_').map((p) => p[0].toUpperCase() + p.substring(1)).join()}';
      expect(File('android/app/src/main/res/drawable-xxxhdpi/icon_$n.webp').existsSync(), isTrue, reason: n);
      expect(File('ios/Runner/Assets.xcassets/$native.appiconset/icon.png').existsSync(), isTrue, reason: native);
      expect(RegExp('ALTERNATE_APPICON_NAMES = "[^"]*\\b$native\\b').allMatches(project).length, 3, reason: '$native in debug, release and profile');
      expect(manifest, contains('android:name=".$native"'));
      expect(File('android/app/src/main/res/mipmap-anydpi-v26/ic_$n.xml').existsSync(), isTrue, reason: n);
    }
    expect('<category android:name="android.intent.category.LAUNCHER"/>\n            </intent-filter>\n        </activity-alias>'.allMatches(manifest).length, names.length + 1, reason: 'the main icon and one for each');
    expect(RegExp('android:enabled="true" android:icon').allMatches(manifest).length, 1, reason: 'one icon at a time');
  });

  testWidgets('follows the rank from Home, never during a workout; the bar is bought and then used', (t) async {
    final asked = <String?>[];
    final d = await AppDriver.open(
      t,
      'app-icon',
      at: DateTime(2026, 12, 27, 18),
      overrides: [setAppIconProvider.overrideWithValue((n) async {
        asked.add(n);
        return true;
      })],
      seed: (db, now) async {
        await fillDemo(db, at: now);
        await CreditsRepository(db).debugAdjustTo(1500, now);
      },
    );
    await d.settle();
    final c = ProviderScope.containerOf(t.element(find.byType(SpotterApp)));
    expect(await t.runAsync(() => d.db.getSetting(StoreKeys.appIcon)), isNull);
    final tier = (await t.runAsync(() => c.read(ranksProvider.future)))!.overall!.tier;
    final plate = AppIcons.nameFor(StoreCatalog.iconPlate, tier), bar = AppIcons.nameFor(StoreCatalog.iconBar, tier);
    expect(asked, [plate], reason: 'asked once, however often Home rebuilds');

    // Under a workout it waits.
    await t.runAsync(() => d.db.putSetting(StoreKeys.appIcon, StoreCatalog.iconSpotter));
    final session = await t.runAsync(() => d.db.into(d.db.sessions).insert(SessionsCompanion.insert(name: 'Test', startedAt: d.now)));
    expect(session, isNotNull);
    await d.go('/train');
    await d.go('/home');
    expect(asked, [plate]);
    await t.runAsync(() => c.read(sessionRepositoryProvider).discard(session!));
    await d.go('/train');
    await d.go('/home');
    expect(asked, [plate, null], reason: 'the main icon');

    final before = (await t.runAsync(() => CreditsRepository(d.db).balance()))!;
    await d.push('/store?shelf=icons');
    expect(find.byType(AppIconCard), findsNWidgets(4));
    await d.tap(key('store-item-icon:plate'));
    expect(asked.last, plate);
    await d.shot('before');
    await d.tap(key('store-item-icon:bar'));
    await d.shot('buy');
    await d.tap(key('purchase-confirm'));
    await d.settle(40);
    await d.shot('unlocked');
    await d.tap(key('unlock-equip'));
    expect(asked.last, bar);
    await d.shot('bar');
    final spent = await t.runAsync(() => CreditsRepository(d.db).balance());
    expect(spent, before - 1200);
    await d.close();
  });
}
