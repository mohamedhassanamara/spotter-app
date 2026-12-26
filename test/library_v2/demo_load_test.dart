// Library v2 demo animations: the loader (no deadlock, cache, timeout, errors, retry) and the demo's load states
// (still at once → animation; timeout and error → still + Retry; no animation → still; customs → silhouette or borrowed demo).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotter/features/library/data/library_media.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';
import 'package:spotter/features/tutorials/presentation/exercise_demo.dart';

import '../owner_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final libraryJson = File(LibraryMeta.assetPath).readAsStringSync();
  late Directory cache;
  // A real GIF (one of the bundled ones) as the "downloaded" body.
  final gifFile = Directory('assets/library/gifs').listSync().whereType<File>().first;
  final gif = gifFile.readAsBytesSync();
  final bundledMedia = gifFile.uri.pathSegments.last.replaceAll('.gif', '');

  setUp(() async {
    LibraryMeta.load(libraryJson);
    cache = await Directory.systemTemp.createTemp('library_gifs');
    LibraryMedia.cacheRoot = () async => cache;
    LibraryMedia.timeout = const Duration(seconds: 15);
  });
  tearDown(() async {
    LibraryMedia.client = http.Client.new;
    if (cache.existsSync()) await cache.delete(recursive: true);
  });

  LibraryItem downloaded() => LibraryMeta.items.firstWhere((i) => !i.gifBundled && i.hasGif);

  group('loader', () {
    test('a download completes and is cached (regression: the in-flight cleanup waited for itself, so it never completed)', () async {
      var calls = 0;
      LibraryMedia.client = () => MockClient((r) async {
            calls++;
            return http.Response.bytes(gif, 200, headers: {'content-type': 'image/gif'});
          });
      final url = LibraryMeta.gifUrl(downloaded());
      final bytes = await LibraryMedia.gifBytes(url).timeout(const Duration(seconds: 5));
      expect(bytes, gif);
      expect(await LibraryMedia.isCached(downloaded()), isTrue);
      // From the cache now: no request, and still no hang.
      expect(await LibraryMedia.gifBytes(url).timeout(const Duration(seconds: 5)), gif);
      expect(calls, 1);
    });

    test('the URL is the pinned commit + videos/<file>.gif', () async {
      Uri? asked;
      LibraryMedia.client = () => MockClient((r) async {
            asked = r.url;
            return http.Response.bytes(gif, 200);
          });
      final item = downloaded();
      await LibraryMedia.gifBytes(LibraryMeta.gifUrl(item));
      expect(asked.toString(), 'https://raw.githubusercontent.com/hasaneyldrm/exercises-dataset/7455efae41b330c265e7cd4b78dfa848e7ce5ebd/videos/${item.file}.gif');
    });

    test('concurrent requests share one download', () async {
      var calls = 0;
      final gate = Completer<void>();
      LibraryMedia.client = () => MockClient((r) async {
            calls++;
            await gate.future;
            return http.Response.bytes(gif, 200);
          });
      final url = LibraryMeta.gifUrl(downloaded());
      final a = LibraryMedia.gifBytes(url), b = LibraryMedia.gifBytes(url);
      gate.complete();
      expect(await Future.wait([a, b]), [gif, gif]);
      expect(calls, 1);
    });

    test('a download over the timeout fails, and a retry downloads again', () async {
      LibraryMedia.timeout = const Duration(milliseconds: 100);
      LibraryMedia.client = () => MockClient((r) => Completer<http.Response>().future);
      final url = LibraryMeta.gifUrl(downloaded());
      await expectLater(LibraryMedia.gifBytes(url), throwsA(isA<TimeoutException>()));
      LibraryMedia.client = () => MockClient((r) async => http.Response.bytes(gif, 200));
      expect(await LibraryMedia.gifBytes(url), gif);
    });

    test('HTTP errors and non-GIF bodies fail and cache nothing', () async {
      final url = LibraryMeta.gifUrl(downloaded());
      LibraryMedia.client = () => MockClient((r) async => http.Response('Not Found', 404));
      await expectLater(LibraryMedia.gifBytes(url), throwsA(isA<HttpException>()));
      LibraryMedia.client = () => MockClient((r) async => http.Response('<html>', 200));
      await expectLater(LibraryMedia.gifBytes(url), throwsA(isA<HttpException>()));
      expect(await LibraryMedia.isCached(downloaded()), isFalse);
    });

    test('bundled GIFs never touch the network', () async {
      serveOwnerAssets();
      LibraryMedia.client = () => MockClient((r) async => fail('no request for a bundled GIF'));
      final item = LibraryMeta.byMedia(bundledMedia)!;
      expect(item.gifBundled, isTrue);
      expect(await LibraryMedia.gifBytes(LibraryMeta.gifUrl(item)), gif);
    });
  });

  group('demo load states', () {
    Future<GifFrames> frames(WidgetTester tester) async => (await tester.runAsync(() => decodeGif(gif)))!;

    Widget host(Widget child) => ProviderScope(child: MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 300, height: 420, child: child)))));

    testWidgets('loading → loaded: the still at once (never a shimmer), then the animation', (tester) async {
      final f = await frames(tester);
      final c = Completer<GifFrames>();
      await tester.pumpWidget(host(DemoAnimation(item: downloaded(), load: (_) => c.future)));
      expect(find.byKey(const ValueKey('demo-thumb')), findsOneWidget);
      expect(find.byKey(const ValueKey('demo-loading')), findsOneWidget);
      expect(find.byKey(const ValueKey('demo-gif')), findsNothing);
      c.complete(f);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('demo-gif')), findsOneWidget);
      expect(find.byKey(const ValueKey('demo-loading')), findsNothing);
      expect(tester.state<DemoAnimationState>(find.byType(DemoAnimation)).state, DemoLoad.loaded);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('timeout: the still stays, with "Animation unavailable · Retry"', (tester) async {
      LibraryMedia.timeout = const Duration(milliseconds: 100);
      await tester.pumpWidget(host(DemoAnimation(item: downloaded(), load: (_) => Completer<GifFrames>().future)));
      await tester.pump(const Duration(seconds: 6));
      expect(tester.state<DemoAnimationState>(find.byType(DemoAnimation)).state, DemoLoad.failed);
      expect(find.text('Animation unavailable · Retry'), findsOneWidget);
      expect(find.byKey(const ValueKey('demo-thumb')), findsOneWidget);
      expect(find.byKey(const ValueKey('demo-loading')), findsNothing);
    });

    testWidgets('error → Retry → loaded', (tester) async {
      final f = await frames(tester);
      var calls = 0;
      await tester.pumpWidget(host(DemoAnimation(
        item: downloaded(),
        load: (_) async {
          calls++;
          if (calls == 1) throw const HttpException('offline');
          return f;
        },
      )));
      await tester.pump();
      expect(find.byKey(const ValueKey('demo-retry')), findsOneWidget);
      expect(find.byKey(const ValueKey('demo-thumb')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('demo-retry')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, 2);
      expect(find.byKey(const ValueKey('demo-retry')), findsNothing);
      expect(find.byKey(const ValueKey('demo-gif')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('no animation: the still, no loading, no Retry, nothing requested', (tester) async {
      final json = {
        'id': 'x', 'media': downloaded().media, 'file': downloaded().file, 'name': 'X', 'load': 'stack', 'no_gif': true, //
      };
      final item = LibraryItem.fromJson(json);
      expect(item.hasGif, isFalse);
      await tester.pumpWidget(host(DemoAnimation(item: item, load: (_) => fail('no load without an animation'))));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.state<DemoAnimationState>(find.byType(DemoAnimation)).state, DemoLoad.none);
      expect(find.byKey(const ValueKey('demo-thumb')), findsOneWidget);
      expect(find.byKey(const ValueKey('demo-loading')), findsNothing);
      expect(find.byKey(const ValueKey('demo-retry')), findsNothing);
    });

    testWidgets('customs: the silhouette, or an approved borrowed demo labeled "Similar movement"', (tester) async {
      await tester.pumpWidget(host(const ExerciseDemo(exerciseId: 'custom_123')));
      await tester.pump();
      expect(find.byKey(const ValueKey('demo-generated')), findsOneWidget);
      expect(find.byType(DemoAnimation), findsNothing);

      LibraryMeta.applyBorrowed({'custom_123': bundledMedia});
      await tester.pumpWidget(host(const ExerciseDemo(key: ValueKey('again'), exerciseId: 'custom_123')));
      await tester.pump();
      expect(find.byType(DemoAnimation), findsOneWidget);
      expect(find.byKey(const ValueKey('demo-similar')), findsOneWidget);
      expect(find.textContaining('Similar movement: ${LibraryMeta.byMedia(bundledMedia)!.name}'), findsOneWidget);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a rejected GIF shows the silhouette, never the wrong still', (tester) async {
      final item = downloaded()..rejectGif = true;
      await tester.pumpWidget(host(ExerciseDemo(exerciseId: item.id)));
      await tester.pump();
      expect(find.byKey(const ValueKey('demo-generated')), findsOneWidget);
      expect(find.byType(DemoAnimation), findsNothing);
    });
  });
}
