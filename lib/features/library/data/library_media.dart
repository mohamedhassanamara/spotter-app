import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/content.dart';
import '../domain/v2/library_meta.dart';

/// Library v2 media, never hotlinked at view time: every thumbnail and the GIFs of my routine exercises are bundled
/// (assets/library/); any other GIF is downloaded once from the dataset's pinned commit into a permanent cache
/// (Application Support/library_gifs, never evicted, unlike the network image caches).
class LibraryMedia {
  LibraryMedia._();

  /// Overridable in tests.
  static Future<Directory> Function() cacheRoot = getApplicationSupportDirectory;
  static http.Client Function() client = http.Client.new;

  /// A download that takes longer fails (the demo then keeps its thumbnail and offers Retry).
  static Duration timeout = const Duration(seconds: 15);

  static final Map<String, Future<Uint8List>> _inFlight = {};

  /// The GIF bytes for a library GIF URL (`LibraryMeta.gifUrl`).
  static Future<Uint8List> gifBytes(String url) {
    final media = LibraryMeta.mediaOfUrl(url);
    final item = media == null ? null : LibraryMeta.byMedia(media);
    if (item == null) throw ArgumentError('not a library GIF: $url');
    if (!Content.gymVisualLicensed) throw StateError('no licence for this animation');
    if (item.gifBundled) return rootBundle.load(LibraryMeta.gifAsset(item)).then((b) => b.buffer.asUint8List());
    // One download per file at a time. The cleanup must not return the removed future: whenComplete would then wait for
    // itself and never complete (the cause of the endless loading in the first v2 build).
    return _inFlight[item.file] ??= _cached(item, url).whenComplete(() {
      _inFlight.remove(item.file);
    });
  }

  static Future<File> _file(LibraryItem item) async => File('${(await cacheRoot()).path}/library_gifs/${item.file}.gif');

  static Future<bool> isCached(LibraryItem item) async => item.gifBundled || (await _file(item)).existsSync();

  static Future<Uint8List> _cached(LibraryItem item, String url) async {
    final f = await _file(item);
    if (f.existsSync()) return f.readAsBytes();
    final c = client();
    try {
      final r = await c.get(Uri.parse(url)).timeout(timeout);
      if (r.statusCode != 200 || r.bodyBytes.length < 6 || String.fromCharCodes(r.bodyBytes.take(3)) != 'GIF') {
        throw HttpException('GIF ${r.statusCode} for $url');
      }
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.part');
      await tmp.writeAsBytes(r.bodyBytes, flush: true);
      await tmp.rename(f.path);
      return r.bodyBytes;
    } finally {
      c.close();
    }
  }

  /// Forgets a cached file that turned out not to decode, so Retry downloads it again.
  static Future<void> evict(String url) async {
    final media = LibraryMeta.mediaOfUrl(url);
    final item = media == null ? null : LibraryMeta.byMedia(media);
    if (item == null || item.gifBundled) return;
    final f = await _file(item);
    if (f.existsSync()) await f.delete();
  }

  /// Downloads (once) the GIFs of these exercises, e.g. everything in the routines that isn't bundled.
  static Future<int> prefetch(Iterable<String> exerciseIds) async {
    if (!Content.gymVisualLicensed) return 0;
    var fetched = 0;
    for (final id in exerciseIds.toSet()) {
      final item = LibraryMeta.of(id);
      if (item == null || !item.hasGif || await isCached(item)) continue;
      try {
        await gifBytes(LibraryMeta.gifUrl(item));
        fetched++;
      } catch (e) {
        debugPrint('GIF prefetch failed for $id: $e');
      }
    }
    return fetched;
  }
}
