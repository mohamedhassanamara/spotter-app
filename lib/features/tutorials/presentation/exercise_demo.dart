import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../../core/domain/muscles.dart';
import '../../../core/theme/app_theme.dart';
import '../../library/domain/v2/library_meta.dart';
import '../../ranks/presentation/anatomy_graph.dart' show ExerciseMuscleThumb;

/// The decoded positions of a moving picture.
class MovementFrames {
  MovementFrames(this.frames, this.durations) : total = durations.fold(Duration.zero, (a, b) => a + b);
  final List<ui.Image> frames;
  final List<Duration> durations;
  final Duration total;

  static Future<MovementFrames> load(String asset) async {
    final codec = await ui.instantiateImageCodecFromBuffer(await rootBundle.loadBuffer(asset));
    final frames = <ui.Image>[];
    final durations = <Duration>[];
    try {
      for (var i = 0; i < codec.frameCount; i++) {
        final f = await codec.getNextFrame();
        frames.add(f.image);
        durations.add(f.duration);
      }
    } catch (_) {
      for (final f in frames) {
        f.dispose();
      }
      rethrow;
    } finally {
      codec.dispose();
    }
    return MovementFrames(frames, durations);
  }

  int at(Duration position) {
    if (total == Duration.zero) return 0;
    var t = Duration(microseconds: position.inMicroseconds % total.inMicroseconds);
    for (var i = 0; i < durations.length; i++) {
      if (t < durations[i]) return i;
      t -= durations[i];
    }
    return durations.length - 1;
  }

  void dispose() {
    for (final f in frames) {
      f.dispose();
    }
  }
}

/// How an exercise is done: our own drawing going through its positions (tap to pause, half speed). Exercises people add themselves
/// show the body with their muscles lit.
class ExerciseDemo extends StatelessWidget {
  const ExerciseDemo({super.key, required this.exerciseId, this.targets = MuscleTargets.empty, this.compact = false});

  final String exerciseId;

  /// What lights up when there is no picture.
  final MuscleTargets targets;
  final bool compact;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(compact ? 16 : 20),
            border: Border.all(color: AppColors.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: LibraryMeta.hasPicture(exerciseId)
              ? MovementPicture(key: ValueKey('demo-$exerciseId'), exerciseId: exerciseId, targets: targets)
              : _Generated(targets: targets),
        ),
      );
}

/// The moving picture of a library exercise. [load] is replaceable in tests.
class MovementPicture extends StatefulWidget {
  const MovementPicture({super.key, required this.exerciseId, this.targets = MuscleTargets.empty, this.load = MovementFrames.load});
  final String exerciseId;
  final MuscleTargets targets;
  final Future<MovementFrames> Function(String asset) load;

  @override
  State<MovementPicture> createState() => MovementPictureState();
}

class MovementPictureState extends State<MovementPicture> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;
  Duration _position = Duration.zero;
  bool _playing = true;
  bool _half = false;
  bool _failed = false;
  int _frame = 0;
  MovementFrames? _frames;

  int get frame => _frame;
  bool get playing => _playing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final frames = await widget.load(LibraryMeta.stepsAsset(widget.exerciseId));
      if (!mounted) return frames.dispose();
      setState(() => _frames = frames);
      if (frames.frames.length > 1) _ticker.start();
    } catch (e) {
      debugPrint('No picture for ${widget.exerciseId}: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onTick(Duration elapsed) {
    final dt = elapsed - _last;
    _last = elapsed;
    if (!_playing) return;
    _position += _half ? dt ~/ 2 : dt;
    // A handful of positions: nothing to redraw in between.
    final f = _frames!.at(_position);
    if (f != _frame) setState(() => _frame = f);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frames?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return _Generated(targets: widget.targets);
    final g = _frames;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedOpacity(
          opacity: g == null ? 0 : 1,
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
          child: g == null
              ? const SizedBox.expand()
              : GestureDetector(
                  onTap: () => setState(() => _playing = !_playing),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: RawImage(key: const ValueKey('demo-picture'), image: g.frames[_frame], fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                  ),
                ),
        ),
        if (g != null && g.frames.length > 1)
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

/// The generated muscle figure, full size.
class _Generated extends StatelessWidget {
  const _Generated({required this.targets});
  final MuscleTargets targets;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => ExerciseMuscleThumb(key: const ValueKey('demo-generated'), targets: targets, size: c.maxWidth),
      );
}
