import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content.dart';
import '../../../core/domain/muscles.dart';
import '../../ranks/presentation/anatomy_graph.dart' show ExerciseMuscleThumb;

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_theme.dart';
import '../../library/data/library_media.dart';
import '../../library/domain/v2/library_meta.dart';
import '../data/media_repository.dart';
import '../three/lifts.dart';
import 'lift_demo.dart';

final mediaRepositoryProvider = Provider((ref) => MediaRepository(ref.watch(databaseProvider)));

final mediaMatchProvider = StreamProvider.family<MediaMatchRow?, String>(
  (ref, id) => ref.watch(mediaRepositoryProvider).watchMatch(id),
);

/// Decoded GIF frames.
class GifFrames {
  GifFrames(this.frames, this.durations) : total = durations.fold(Duration.zero, (a, b) => a + b);
  final List<ui.Image> frames;
  final List<Duration> durations;
  final Duration total;

  void dispose() {
    for (final f in frames) {
      f.dispose();
    }
  }
}

Future<GifFrames> decodeGif(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frames = <ui.Image>[];
  final durations = <Duration>[];
  try {
    for (var i = 0; i < codec.frameCount; i++) {
      final f = await codec.getNextFrame();
      frames.add(f.image);
      // Browsers treat ≤ 10 ms as 100 ms; do the same so broken GIFs don't race.
      durations.add(f.duration.inMilliseconds <= 10 ? const Duration(milliseconds: 100) : f.duration);
    }
  } finally {
    codec.dispose();
  }
  return GifFrames(frames, durations);
}

/// Bumped when a Library review fix changes what an exercise shows (name, GIF, borrowed demo).
final libraryRevisionProvider = NotifierProvider<LibraryRevision, int>(LibraryRevision.new);

class LibraryRevision extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

/// What an exercise's demo shows: its own library media, a borrowed one ("Similar movement", customs only), or nothing
/// (the silhouette: customs without a borrowed demo, GIFs rejected in review).
({LibraryItem? item, bool borrowed}) demoSourceFor(String exerciseId) {
  if (!Content.gymVisualLicensed) return (item: null, borrowed: false);
  final own = LibraryMeta.of(exerciseId);
  if (own != null) return (item: own.hasThumb ? own : null, borrowed: false);
  final b = LibraryMeta.borrowedFor(exerciseId);
  return (item: b != null && b.hasThumb ? b : null, borrowed: b != null);
}

/// The 3D demonstration for an exercise: the bundled still at once, crossfading to the looping animation (play/pause,
/// 0.5×) when it has loaded. Never empty and never stuck: a download that fails or takes over 15 s leaves the still with
/// "Animation unavailable · Retry"; exercises without an animation keep the still; customs show the body with their muscles lit.
class ExerciseDemo extends ConsumerWidget {
  const ExerciseDemo({super.key, required this.exerciseId, this.targets = MuscleTargets.empty, this.compact = false});

  final String exerciseId;

  /// Without library media, the demo shows the body with these muscles lit (never a photo).
  final MuscleTargets targets;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(libraryRevisionProvider);
    final src = demoSourceFor(exerciseId);
    final item = src.item;
    final lift = item == null ? Lift.of(exerciseId) : null;
    if (lift != null) return LiftDemo(key: ValueKey('demo-lift-$exerciseId'), lift: lift, targets: targets);
    final frame = AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(compact ? 16 : 20),
          border: Border.all(color: AppColors.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: item == null
            ? _Generated(targets: targets)
            : DemoAnimation(key: ValueKey('demo-${item.media}'), item: item, compact: compact),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        frame,
        if (item != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              src.borrowed ? 'Similar movement: ${item.name} · Animation © Gym visual' : 'Animation © Gym visual',
              key: ValueKey(src.borrowed ? 'demo-similar' : 'demo-credit'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

/// Load state of a demo animation.
enum DemoLoad { loading, loaded, failed, none }

/// A library item's still, then its animation. [load] is replaceable in tests.
class DemoAnimation extends StatefulWidget {
  const DemoAnimation({super.key, required this.item, this.compact = false, this.load});
  final LibraryItem item;
  final bool compact;
  final Future<GifFrames> Function(String url)? load;

  static Future<GifFrames> defaultLoad(String url) async {
    final bytes = await LibraryMedia.gifBytes(url);
    try {
      return await decodeGif(bytes);
    } catch (_) {
      await LibraryMedia.evict(url); // a bad file must not stay cached
      rethrow;
    }
  }

  @override
  State<DemoAnimation> createState() => DemoAnimationState();
}

class DemoAnimationState extends State<DemoAnimation> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  Duration _position = Duration.zero;
  bool _playing = true;
  bool _half = false;
  DemoLoad _state = DemoLoad.loading;
  GifFrames? _frames;
  int _attempt = 0;

  DemoLoad get state => _state;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (widget.item.hasGif) {
      _load();
    } else {
      _state = DemoLoad.none;
    }
  }

  Future<void> _load() async {
    final attempt = ++_attempt;
    setState(() => _state = DemoLoad.loading);
    try {
      // The download has its own timeout; this one also covers decoding and a slow disk.
      final frames = await (widget.load ?? DemoAnimation.defaultLoad)(LibraryMeta.gifUrl(widget.item)).timeout(LibraryMedia.timeout + const Duration(seconds: 5));
      if (!mounted || attempt != _attempt) {
        frames.dispose();
        return;
      }
      setState(() {
        _frames = frames;
        _state = DemoLoad.loaded;
      });
      if (frames.frames.length > 1) _ticker.start();
    } catch (e) {
      debugPrint('Demo animation failed for ${widget.item.id}: $e');
      if (mounted && attempt == _attempt) setState(() => _state = DemoLoad.failed);
    }
  }

  void _onTick(Duration elapsed) {
    final dt = elapsed - _last;
    _last = elapsed;
    if (!_playing) return;
    setState(() => _position += _half ? dt ~/ 2 : dt);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frames?.dispose();
    super.dispose();
  }

  int _frameAt(GifFrames g) {
    if (g.total == Duration.zero) return 0;
    var t = Duration(microseconds: _position.inMicroseconds % g.total.inMicroseconds);
    for (var i = 0; i < g.durations.length; i++) {
      if (t < g.durations[i]) return i;
      t -= g.durations[i];
    }
    return g.durations.length - 1;
  }

  @override
  Widget build(BuildContext context) {
    final g = _frames;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          LibraryMeta.thumbAsset(widget.item),
          key: const ValueKey('demo-thumb'),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        if (g != null)
          AnimatedOpacity(
            opacity: _state == DemoLoad.loaded ? 1 : 0,
            duration: reduce ? Duration.zero : const Duration(milliseconds: 250),
            child: GestureDetector(
              onTap: () => setState(() => _playing = !_playing),
              child: RawImage(key: const ValueKey('demo-gif'), image: g.frames[_frameAt(g)], fit: BoxFit.contain, filterQuality: FilterQuality.medium),
            ),
          ),
        if (_state == DemoLoad.loading)
          Positioned(
            right: 10,
            top: 10,
            child: SizedBox(key: ValueKey('demo-loading'), width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textTertiary)),
          ),
        if (_state == DemoLoad.failed)
          Positioned(
            left: 0,
            right: 0,
            bottom: 8,
            child: Center(
              child: Material(
                color: Colors.black.withValues(alpha: 0.65),
                shape: const StadiumBorder(),
                child: InkWell(
                  key: const ValueKey('demo-retry'),
                  customBorder: const StadiumBorder(),
                  onTap: _load,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Text('Animation unavailable · Retry', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ),
        if (_state == DemoLoad.loaded && g != null && g.frames.length > 1)
          Positioned(
            right: 8,
            bottom: 8,
            child: Row(
              children: [
                _Pill(label: _half ? '0.5×' : '1×', active: _half, onTap: () => setState(() => _half = !_half)),
                const SizedBox(width: 8),
                _Pill(
                  icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  onTap: () => setState(() => _playing = !_playing),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({this.label, this.icon, this.active = false, required this.onTap});
  final String? label;
  final IconData? icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppColors.primary : Colors.black.withValues(alpha: 0.65),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          width: 60,
          child: Center(
            child: icon != null
                ? Icon(icon, color: Colors.white, size: 26)
                : Text(label!,
                    style: TextStyle(
                      color: active ? AppColors.onPrimary : Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    )),
          ),
        ),
      ),
    );
  }
}

/// The generated muscle figure, full size (no GIF for this exercise).
class _Generated extends StatelessWidget {
  const _Generated({required this.targets});
  final MuscleTargets targets;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => ExerciseMuscleThumb(key: const ValueKey('demo-generated'), targets: targets, size: c.maxWidth),
      );
}

/// Keeps matches up to date and prefetches demos for every routine exercise.
final mediaBootstrapProvider = FutureProvider<void>((ref) async {
  final catalog = await ref.watch(catalogProvider.future);
  final repo = ref.read(mediaRepositoryProvider);
  await repo.ensureMatched(catalog, now: ref.read(clockProvider)());
  final routines = await ref.watch(routinesProvider.future);
  await repo.prefetch([for (final r in routines) ...r.exercises.map((e) => e.exerciseId)]);
});
