import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/theme/theme_registry.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cardio_live.dart';
import 'package:spotter/features/cardio/data/cardio_plan.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/plan_json.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/session_text.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart' show BiologicalSex;
import 'package:spotter/features/ranks/presentation/rank_up_screen.dart';
import 'package:spotter/features/readiness/domain/readiness.dart';
import 'package:spotter/features/store/data/store_keys.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/ego_penalty.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';

import 'package:spotter/router.dart';

import '../support/demo_data.dart';
import '../support/fake_cardio.dart';
import 'app_driver.dart';
import 'lighter_day_look_test.dart' show lighterWorkout;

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

  Future<AppDriver> open(WidgetTester tester, {String theme = 'mint_dark', int ego = 0, String? skin, Future<void> Function(AppDatabase db)? more, DateTime Function()? clock}) => AppDriver.open(
        tester,
        'site',
        at: now,
        clock: clock,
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
      ('ladder', '/ladder', 1), ('store', '/store', 1), ('store-themes', '/store?shelf=themes', 1), ('store-spotters', '/store?shelf=spotters', 1), ('season', '/season', 2), ('achievements', '/achievements', 2), ('card', '/my-card', 1), //
      ('engine', '/cardio/engine', 1), ('engine-ladder', '/ladder/engine', 1), ('inventory', '/inventory', 1),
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

  // A Red day, one set done. (On a Yellow one the demo history is due for full weights.)
  site('logger lighter', (t) async {
    final d = await open(t, more: (db) => lighterWorkout(db, now, ReadinessBand.red, lastWeek: false));
    await d.go('/workout', 40);
    await d.tap(find.byTooltip('Complete set').hitTestable(), 30);
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, 900));
    await d.settle(20);
    await d.shot('logger-lighter');
    await d.close();
  });

  // A 10K plan in its third week, everything done so far, and today's intervals running.
  site('cardio plan', (t) async {
    final started = DateTime(2026, 11, 23);
    final d = await open(t, more: (db) async {
      const q = Questionnaire(raceGoal: RaceGoal.r10k, runAbility: RunAbility.thirtyPlus, preferredWeekdays: {1, 3, 6}, equipment: Equipment(treadmill: true), age: 31, sex: BiologicalSex.male);
      final spec = await CardioPlanController(db).create(q, level: 10, now: started);
      final plan = generatePlan(spec.input);
      for (final s in plan.weeks.expand((w) => w.sessions)) {
        final day = plan.dateOf(s);
        if (!day.isBefore(DateTime(2026, 12, 9))) continue;
        final at = day.add(const Duration(hours: 18));
        await db.into(db.importedSessions).insert(ImportedSessionsCompanion.insert(
              healthWorkoutId: 'site-${s.key}', activityType: 'running', title: sessionTitle(s), startedAt: at, endedAt: at.add(Duration(seconds: s.seconds)), durationSec: s.seconds, importedAt: at, //
              avgHr: const Value(144), load: Value(s.load), planId: Value(spec.id), planKey: Value(s.key), completionPct: const Value(100), planWeek: Value(s.week), plannedJson: Value(jsonEncode(plannedSessionToJson(s))), //
              inZonePct: Value(s.week == 2 && day.weekday == 3 ? 62 : 84), aboveZonePct: Value(s.week == 2 && day.weekday == 3 ? 34 : 6), rating: const Value('justRight'), xpEarned: const Value(45),
            ));
      }
    });
    await d.go('/cardio');
    await d.shot('cardio-plan');
    await d.push(Routes.cardioPlan);
    await d.shot('cardio-weeks');
    d.router.pop();
    await d.settle(8);
    await d.push(Routes.cardioWeek(2));
    await d.shot('cardio-report');
    d.router.pop();
    await d.settle(8);
    await d.close();
  });

  for (final landscape in [false, true]) {
    site('cardio live landscape $landscape', (t) async {
      var at = now;
      final d = await open(t, clock: () => at);
      final c = ProviderScope.containerOf(rootNavigatorKey.currentContext!);
      final run = (await t.runAsync(() => c.read(cardioRunnerProvider).start(PlannedSession(week: 0, dayOffset: 0, weekday: 3, type: SessionType.intervals, modality: CardioModality.treadmill, title: 'Intervals', why: '', blocks: const [
                StepBlock([SessionStep(StepKind.warmup, 480, 1, 'warm up')]),
                StepBlock([SessionStep(StepKind.work, 240, 4, 'hard'), SessionStep(StepKind.recovery, 180, 1, 'easy')], reps: 4),
                StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'cool down')]),
              ]))))!;
      at = now.add(const Duration(minutes: 16, seconds: 23));
      if (landscape) {
        final v = t.view, s = v.physicalSize;
        v.physicalSize = Size(s.height, s.width);
        v
          ..padding = const FakeViewPadding(left: 118, right: 118, bottom: 42)
          ..viewPadding = const FakeViewPadding(left: 118, right: 118, bottom: 42);
      }
      await d.go('/cardio');
      await d.push(Routes.cardioLive);
      c.read(cardioBeatProvider.notifier).set(CardioBeat(runId: run.id, at: at, bpm: 166, kcal: 214, zone: 4));
      await d.settle();
      await d.shot(landscape ? 'cardio-wide' : 'cardio-live');
      await d.close();
    });
  }

  site('finish', (t) async {
    var at = now;
    final d = await open(t, clock: () => at);
    await down(d, 300);
    await d.tap(find.textContaining('Start '), 30);
    for (var i = 0; i < 60 && find.byTooltip('Complete set').hitTestable().evaluate().isNotEmpty; i++) {
      await d.tap(find.byTooltip('Complete set').hitTestable(), 5);
    }
    at = now.add(const Duration(minutes: 58));
    await t.tap(find.text('Finish').first);
    await d.settle(10);
    await t.tap(find.byKey(const ValueKey('finish-confirm')));
    await d.settle(12);
    if (find.byKey(const ValueKey('keep-routine')).evaluate().isNotEmpty) await t.tap(find.byKey(const ValueKey('keep-routine')));
    // The moment itself: the words have landed and the burst is gone.
    for (var i = 0; i < 90 && find.textContaining('in the bank').evaluate().isEmpty; i++) {
      await d.settle(1);
    }
    await d.settle(16);
    await d.shot('finish');
    await d.settle(40);
    await d.shot('summary');
    await d.close();
  });
}
