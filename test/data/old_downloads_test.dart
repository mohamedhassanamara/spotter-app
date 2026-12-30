import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/library/data/old_downloads.dart';

void main() {
  test('the downloaded animations of older versions go, everything next to them stays', () async {
    final root = Directory.systemTemp.createTempSync('spotter_support');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/library_gifs/a.gif').createSync(recursive: true);
    final log = File('${root.path}/errors.log')..createSync();
    await removeOldDownloads(root);
    expect(Directory('${root.path}/library_gifs').existsSync(), isFalse);
    expect(log.existsSync(), isTrue);
    await removeOldDownloads(root);
  });
}
