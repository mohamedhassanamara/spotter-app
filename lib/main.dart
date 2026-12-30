import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/ui/burst.dart';
import 'features/cardio/presentation/engine_orb.dart';
import 'features/library/data/old_downloads.dart';
import 'features/gamification/presentation/flames/shader_flame.dart';
import 'app.dart';
import 'core/db/database.dart';
import 'core/diagnostics/error_log.dart';
import 'core/providers.dart';
import 'features/watch/data/watch_sync.dart';
import 'features/store/data/app_icon.dart';
import 'bootstrap.dart';

/// Android starts this without a screen when the watch has news and the app is closed (WearHub.kt): it carries out what was done on the wrist,
/// answers, and is stopped when the app is opened.
@pragma('vm:entry-point')
Future<void> watchMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ErrorLog.instance.init();
  final db = AppDatabase.open();
  await bootstrapDatabase(db);
  final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
  container.listen(watchSyncProvider, (_, _) {});
  container.read(watchSyncProvider)
    ..background = true
    ..start();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ErrorLog.instance.init();
  ErrorLog.instance.installGlobalHandlers();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final db = AppDatabase.open();
  await bootstrapDatabase(db);

  runApp(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db), setAppIconProvider.overrideWithValue(setPhoneIcon)],
    child: const SpotterApp(),
  ));
  // The first burst and the first flame should not wait for their shaders.
  unawaited(Burst.preload());
  unawaited(ShaderFlame.preload());
  unawaited(EngineOrbPainter.preload());
  unawaited(removeOldDownloads());
}
