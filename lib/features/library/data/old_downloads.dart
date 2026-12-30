import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Older versions downloaded exercise animations (`library_gifs`, up to 100 MB). The pictures are in the app now, so the folder goes.
Future<void> removeOldDownloads([Directory? root]) async {
  try {
    final dir = Directory('${(root ?? await getApplicationSupportDirectory()).path}/library_gifs');
    if (await dir.exists()) await dir.delete(recursive: true);
  } on Exception catch (_) {
    // Only space: the next start tries again.
  }
}
