import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/domain/muscles.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/stage_palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/three/mesh.dart';
import '../../../core/three/raster.dart';
import '../three/lifts.dart';
import '../three/stage.dart';

/// Our own exercise demo: a figure doing the lift, the muscles at work glowing. Drag to walk around it, tap to stop it.
///
/// With Reduce Motion it stands at the far end of the lift until someone presses play.
class LiftDemo extends StatefulWidget {
  const LiftDemo({super.key, required this.lift, required this.targets});
  final Lift lift;
  final MuscleTargets targets;

  @override
  State<LiftDemo> createState() => _LiftDemoState();
}

class _LiftDemoState extends State<LiftDemo> with SingleTickerProviderStateMixin {
  static const _body = 'assets/three/body.bin';
  late final _ticker = createTicker(_tick);
  final _frame = ValueNotifier(0);
  Stage? _stage;
  ui.Image? _light;
  Duration _last = Duration.zero;
  double _time = 0, _turned = 0, _spin = 0;
  bool? _playing;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _light = Light.ready;
    final mesh = Mesh.ready(_body);
    if (mesh != null) _build(mesh);
    if (_stage == null || _light == null) _load();
  }

  Future<void> _load() async {
    final mesh = await Mesh.load(_body), light = await Light.load();
    if (!mounted) return;
    setState(() {
      _light = light;
      _build(mesh);
    });
  }

  void _build(Mesh mesh) => _stage = Stage(widget.lift, mesh, works: widget.targets.primary.toSet(), helps: widget.targets.secondary.toSet());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_playing == null) {
      _playing = !reduceMotion(context);
      if (!_playing!) _time = (widget.lift.startsLow ? widget.lift.lift : widget.lift.lower) + .1;
      if (_playing!) _ticker.start();
    }
  }

  void _tick(Duration now) {
    // A frame that comes late (a page sliding in) does not make the figure jump.
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    if (_playing!) _time += _slow ? dt * .4 : dt;
    if (_spin != 0) {
      _turned += _spin * dt;
      _spin *= 1 - 4 * dt;
      if (_spin.abs() < .02) _spin = 0;
    }
    _frame.value++;
    if (!_playing! && _spin == 0) _rest();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _rest() => _ticker.stop();

  void _toggle() {
    Haptics.select();
    setState(() => _playing = !_playing!);
    if (_playing!) _wake();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stage = _stage, light = _light;
    final names = widget.targets.primary.map((m) => m.label).join(', ');
    return Semantics(
      container: true,
      label: 'How it is done, as a moving figure.${names.isEmpty ? '' : ' Works: $names.'}',
      child: AspectRatio(
        aspectRatio: 1.08,
        child: Stack(fit: StackFit.expand, children: [
          GestureDetector(
            key: const ValueKey('lift-stage'),
            behavior: HitTestBehavior.opaque,
            onTap: _toggle,
            excludeFromSemantics: true,
            onHorizontalDragStart: (_) => _spin = 0,
            onHorizontalDragUpdate: (d) {
              _turned += d.delta.dx * .011;
              _frame.value++;
            },
            onHorizontalDragEnd: (d) {
              if (reduceMotion(context)) return;
              _spin = (d.velocity.pixelsPerSecond.dx * .011).clamp(-9.0, 9.0);
              _wake();
            },
            child: stage == null || light == null
                ? const SizedBox.expand()
                : RepaintBoundary(
                    child: CustomPaint(
                      painter: _LiftPainter(this, stage, light, _colors(context), _frame),
                    ),
                  ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Row(children: [
              _Button(key: const ValueKey('lift-slow'), label: _slow ? 'Normal speed' : 'Slow motion', on: _slow, icon: Icons.slow_motion_video_rounded, onTap: () {
                Haptics.select();
                setState(() => _slow = !_slow);
              }),
              _Button(key: const ValueKey('lift-play'), label: _playing! ? 'Pause' : 'Play', icon: _playing! ? Icons.pause_rounded : Icons.play_arrow_rounded, onTap: _toggle),
            ]),
          ),
        ]),
      ),
    );
  }

  static StageColors _colors(BuildContext context) => StageColors.of(light: Theme.of(context).brightness == Brightness.light, work: context.tokens.mint);
}

class _Button extends StatelessWidget {
  const _Button({super.key, required this.label, required this.icon, required this.onTap, this.on = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onTap,
        tooltip: label,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: Icon(icon, size: 24, color: on ? context.tokens.action : AppColors.textSecondary),
      );
}

class _LiftPainter extends CustomPainter {
  _LiftPainter(this.state, this.stage, this.light, this.colors, Listenable frame) : super(repaint: frame);
  final _LiftDemoState state;
  final Stage stage;
  final ui.Image light;
  final StageColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    stage.paint(canvas, size, light, t: stage.lift.phase(state._time), colors: colors, yaw: stage.lift.yaw + state._turned);
  }

  @override
  bool shouldRepaint(_LiftPainter old) => old.stage != stage || old.colors.work != colors.work || old.colors.body != colors.body;
}
