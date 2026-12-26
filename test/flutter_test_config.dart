import 'dart:async';
import 'dart:io';
import 'dart:ui' show loadFontFromList;

import 'package:spotter/core/content.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';

/// The programme code is tested with the owner's own files, which no build carries (see lib/core/content.dart).
/// Text is measured in the app's own fonts, not in the test font (whose every letter is a full square).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Content.ownerFile = (path) => File(path).readAsString();
  Content.gymVisualLicensed = true;
  liftoffStreakDays = 177;
  for (final (file, family) in const [
    ('Barlow-Regular', 'Barlow'),
    ('Barlow-Medium', 'Barlow'),
    ('Barlow-SemiBold', 'Barlow'),
    ('Barlow-Bold', 'Barlow'),
    ('BarlowCondensed-SemiBold', 'Barlow Condensed'),
    ('BarlowCondensed-Bold', 'Barlow Condensed'),
  ]) {
    await loadFontFromList(File('assets/fonts/$file.ttf').readAsBytesSync(), fontFamily: family);
  }
  await testMain();
}
