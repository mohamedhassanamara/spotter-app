import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:spotter/app.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/content.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/theme/active_theme.dart';
import 'package:spotter/core/theme/theme_pack.dart';
import 'package:spotter/features/store/data/store_providers.dart' show shownTheme;
import '../support/fake_health.dart';
import 'package:spotter/core/notifications/notification_service.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/router.dart';

import '../golden/golden_helpers.dart';

class QuietNotifications extends NotificationService {
  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> scheduleRestDone(DateTime at, {String body = ''}) async {}
  @override
  Future<void> cancelRest() async {}
  @override
  Future<void> scheduleStreakReminder(DateTime at, {required String body}) async {}
  @override
  Future<void> cancelStreakReminder() async {}
}

/// The whole app on the host, at the size of a phone: taps go through the real router, pictures come out as PNG. Seconds, not minutes.
/// Pictures are written only when LOOK=<folder> is set.
class AppDriver {
  AppDriver(this.tester, this.db, this.now, this.name);
  final WidgetTester tester;
  final AppDatabase db;
  final DateTime now;
  final String name;
  int _n = 0;

  static final folder = Platform.environment['LOOK'];
  static const phones = {'17pro': (Size(402, 874), 59.0, 34.0), 'mini': (Size(375, 812), 50.0, 34.0), 'se': (Size(375, 667), 20.0, 0.0), 'max': (Size(440, 956), 62.0, 34.0)};

  static Future<AppDriver> open(
    WidgetTester tester,
    String name, {
    bool onboarded = true,
    String phone = '17pro',
    double text = 1,
    DateTime? at,
    DateTime Function()? clock,
    List<(int daysAgo, String exercise, double kg, int reps)> history = const [],
    Future<void> Function(AppDatabase db, DateTime now)? seed,
    FakeHealthDataSource? health,
    List<Override> overrides = const [],
  }) async {
    await loadGoldenFonts();
    // Text the bundle loaded in an earlier test belongs to that test's clock: waiting for it here would never end.
    rootBundle.clear();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    // What a stranger gets: none of the owner's files (flutter_test_config.dart serves them to the other tests).
    final (file, licensed, streak) = (Content.ownerFile, Content.gymVisualLicensed, liftoffStreakDays);
    Content.ownerFile = null;
    Content.gymVisualLicensed = false;
    liftoffStreakDays = 0;
    addTearDown(() {
      Content.ownerFile = file;
      Content.gymVisualLicensed = licensed;
      liftoffStreakDays = streak;
    });
    final now = at ?? DateTime(2026, 10, 14, 18);
    final (size, top, bottom) = phones[phone]!;
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = size * 2
      ..padding = FakeViewPadding(top: top * 2, bottom: bottom * 2)
      ..viewPadding = FakeViewPadding(top: top * 2, bottom: bottom * 2);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await bootstrapDatabase(db);
      if (onboarded) await db.putSetting(SettingsModel.kOnboarded, 'true');
      if (history.isNotEmpty) {
        final catalog = {for (final e in await db.select(db.exercises).get()) e.name: e.id};
        await db.into(db.bodyWeights).insert(BodyWeightsCompanion.insert(measuredAt: now.subtract(const Duration(days: 1)), kg: 80, source: 'manual'));
        final info = await ExerciseRepository(db).watchCatalog().first;
        final s = LiftoffImportService(db);
        final csv = StringBuffer('Date,Duration,Workout Name,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,RPE,Notes\n');
        String two(int v) => v.toString().padLeft(2, '0');
        for (final (days, ex, kg, reps) in history) {
          final d = now.subtract(Duration(days: days));
          for (var i = 0; i < 3; i++) {
            csv.write('${d.year}-${two(d.month)}-${two(d.day)} 08:00:00,00 hours 58 minutes 00 seconds,,$ex,$i,${(kg * 2.2046226).toStringAsFixed(2)},$reps,0,0,,\n');
          }
        }
        await s.commit(await s.preview(csv.toString(), catalog: info, manual: {for (final (_, ex, _, _) in history) if (catalog[ex] != null) ex: catalog[ex]!}), catalog: info, settings: const SettingsModel(), now: now);
      }
      await seed?.call(db, now);
      ActiveTheme.equip(await shownTheme(db));
    });
    addTearDown(() => ActiveTheme.equip(ThemePack.mintDark));
    final d = AppDriver(tester, db, now, name);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(QuietNotifications()),
        healthSourceProvider.overrideWithValue(health ?? FakeHealthDataSource()),
        clockProvider.overrideWithValue(clock ?? () => now),
        ...overrides,
      ],
      child: RepaintBoundary(key: const ValueKey('app-picture'), child: const SpotterApp()),
    ));
    await d.settle();
    return d;
  }

  Future<void> settle([int n = 22]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
      await tester.pump(const Duration(milliseconds: 90));
    }
  }

  GoRouter get router => GoRouter.of(rootNavigatorKey.currentContext!);

  Future<void> go(String route, [int n = 22]) async {
    router.go(route);
    await settle(n);
  }

  Future<void> push(String route, [int n = 22]) async {
    router.push(route);
    await settle(n);
  }

  Future<void> tap(Object what, [int n = 14]) async {
    final f = switch (what) { final Finder f => f, final Key k => find.byKey(k), _ => find.text('$what') };
    expect(f, findsWidgets, reason: '$what');
    await tester.ensureVisible(f.first);
    await tester.pump();
    await tester.tap(f.first);
    await settle(n);
  }

  Future<void> scroll(double dy) async {
    await tester.drag(find.byType(Scrollable).first, Offset(0, -dy));
    await settle(6);
  }

  /// Saves what is on screen as `<name>-<n>-<what>.png`.
  Future<void> shot(String what) async {
    expect(tester.takeException(), isNull, reason: what);
    _n++;
    if (folder == null) return;
    final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('app-picture')));
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$folder/$name-${_n.toString().padLeft(2, '0')}-$what.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await settle(4);
    await tester.runAsync(db.close);
  }
}

/// Three weeks of ordinary training.
const someHistory = [
  (20, 'Bench Press', 60.0, 8), (20, 'Barbell Row', 60.0, 8), (18, 'Squat', 80.0, 8), (18, 'Leg Curl', 45.0, 10), //
  (15, 'Bench Press', 62.5, 8), (15, 'Lat Pulldown', 55.0, 10), (13, 'Squat', 85.0, 8), (11, 'Deadlift', 110.0, 6),
  (8, 'Bench Press', 65.0, 7), (8, 'Lat Pulldown', 57.5, 10), (6, 'Squat', 87.5, 8), (4, 'Deadlift', 115.0, 6),
  (2, 'Bench Press', 65.0, 8), (2, 'Barbell Row', 65.0, 8), (1, 'Squat', 90.0, 7), (1, 'Leg Curl', 50.0, 10),
];
