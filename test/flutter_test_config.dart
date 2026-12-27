import 'dart:async';
import 'dart:io';

import 'package:spotter/core/content.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';

/// The programme code is tested with the owner's own files, which no build carries (see lib/core/content.dart).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Content.ownerFile = (path) => File(path).readAsString();
  Content.gymVisualLicensed = true;
  liftoffStreakDays = 177;
  await testMain();
}
