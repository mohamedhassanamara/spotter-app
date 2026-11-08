import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/app_theme.dart';

/// Golden tests render the iOS system font names as the bundled Barlow, so screenshots are readable text, the same on every machine
/// (the host has no SF Pro). Call once per test file, before the first pump.
Future<void> loadGoldenFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final family in [AppType.ui, AppType.display]) {
    final loader = FontLoader(family);
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final bytes = File('assets/fonts/Barlow-$w.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  // The Material icon font from the Flutter SDK, so icons are drawn and not boxes.
  final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.path;
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}

/// iPhone-sized dark app around [child].
Widget goldenApp(Widget child) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildAppTheme(), home: child);

void useIphone(WidgetTester tester, {double height = 2622}) {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = Size(1206, height);
  addTearDown(tester.view.reset);
}
