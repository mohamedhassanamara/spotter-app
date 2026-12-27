// The app with ten weeks of made-up training in it, to look at on a simulator. Never part of a build people get.
//   flutter build ios --simulator --debug -t tool/demo/main_demo.dart
// The data is written once, on the first start with an empty database.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotter/app.dart';
import 'package:spotter/app_providers.dart' show healthSourceProvider;
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/diagnostics/error_log.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';

import '../../test/support/demo_data.dart';
import '../../test/support/fake_cardio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ErrorLog.instance.init();
  ErrorLog.instance.installGlobalHandlers();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final db = AppDatabase.open();
  await bootstrapDatabase(db);
  final w = Stopwatch()..start();
  await fillDemo(db);
  debugPrint('DEMO ready in ${w.elapsed}');
  // Apple Health is never asked for or read here: both sources are made up.
  runApp(ProviderScope(overrides: [
    databaseProvider.overrideWithValue(db),
    healthSourceProvider.overrideWithValue(SampleHealth()),
    cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource(vo2: 44, rhr: 57)),
  ], child: const SpotterApp()));
}
