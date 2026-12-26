import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lets a test read the asset files that stay out of every build (the owner's licensed animations) straight from the repository.
void serveOwnerAssets() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  messenger.setMockMessageHandler('flutter/assets', (message) async {
    final key = Uri.decodeFull(String.fromCharCodes(message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes)));
    for (final f in [File('build/unit_test_assets/$key'), File(key)]) {
      if (f.existsSync()) return ByteData.sublistView(f.readAsBytesSync());
    }
    return null;
  });
  addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
}
