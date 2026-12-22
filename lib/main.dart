import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/ui/burst.dart';
import 'features/cardio/presentation/engine_orb.dart';
import 'features/gamification/presentation/flames/shader_flame.dart';
import 'app.dart';
import 'core/db/database.dart';
import 'core/diagnostics/error_log.dart';
import 'core/providers.dart';
import 'bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ErrorLog.instance.init();
  ErrorLog.instance.installGlobalHandlers();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final db = AppDatabase.open();
  await bootstrapDatabase(db);

  runApp(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: const SpotterApp(),
  ));
  // The first burst and the first flame should not wait for their shaders.
  unawaited(Burst.preload());
  unawaited(ShaderFlame.preload());
  unawaited(EngineOrbPainter.preload());
}
