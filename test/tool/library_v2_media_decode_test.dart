// Decodes every library GIF and thumbnail with the engine's codec (what the app does), from a clone of the dataset.
//
//   LIBRARY_DATASET=<clone at the pinned commit> flutter test test/tool/library_v2_media_decode_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final dataset = Platform.environment['LIBRARY_DATASET'];

  test('every library GIF and thumbnail decodes', () async {
    final library = jsonDecode(File('assets/library/library.json').readAsStringSync()) as Map<String, dynamic>;
    final failures = <String>[];
    var frames = 0;
    for (final e in (library['exercises'] as List).cast<Map<String, dynamic>>()) {
      for (final path in ['$dataset/videos/${e['file']}.gif', 'assets/library/thumbs/${e['media']}.jpg']) {
        try {
          final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
          frames += codec.frameCount;
          final f = await codec.getNextFrame();
          f.image.dispose();
          codec.dispose();
        } catch (err) {
          failures.add('${e['name']} $path: $err');
        }
      }
    }
    // ignore: avoid_print
    print('decoded ${(library['exercises'] as List).length} GIFs + thumbnails, $frames frames, ${failures.length} failures');
    expect(failures, isEmpty);
  }, skip: dataset == null ? 'set LIBRARY_DATASET' : false, timeout: const Timeout(Duration(minutes: 10)));
}
