import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/ui/ui.dart';
import '../../../core/motion.dart';
import 'mascot_painter.dart';
import 'mascot_pose.dart';
import '../application/companion_controller.dart' show companionRandom;

/// Spotter, alive: idle breathing, random blinks, per-state motion (waving hand, hype hops, sleepy sway) and a smooth blend
/// into every new [state]. Under Reduce Motion it holds the key pose and cross-fades between states.
class MascotView extends StatefulWidget {
  const MascotView({
    super.key,
    required this.concept,
    required this.state,
    this.size = 120,
    this.speed = 1,
    this.rankColor,
    this.animate = true,
    this.talking = false,
    this.outfit,
  });

  /// What Spotter wears; null: the store's equipped cosmetics ([spotterWardrobe]).
  final MascotOutfit? outfit;

  final MascotConcept concept;
  final MascotState state;
  final double size;

  /// Playback speed of every motion (the lab's slider).
  final double speed;
  final Color? rankColor;

  /// False draws the key pose only (galleries, tests).
  final bool animate;

  /// True while a line is being shown: the mouth flaps in syllable-like beats.
  final bool talking;

  /// Host widget tests (`FLUTTER_TEST`) get still poses, so `pumpAndSettle` on any screen with Spotter settles.
  /// Tests of the rig itself set this to true.
  static bool debugForceAnimate = false;
  static final bool _hostTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  bool get _runs => animate && (debugForceAnimate || !_hostTest);

  @override
  State<MascotView> createState() => _MascotViewState();
}

class _MascotViewState extends State<MascotView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _rnd = companionRandom();
  Duration _last = Duration.zero;
  double _t = 0; // seconds, scaled by speed
  double _blendFrom = 1; // 0 → 1 while blending into the new state
  MascotPose _from = MascotPose.of(MascotState.idle);
  double _nextBlink = 2.5;
  double _blinkStart = -1;
  MascotPose? _shown; // the pose on screen last frame: new states blend from here, even mid-blend
  double _talk = 0; // 0..1, eased toward the talking flag so the mouth settles shut

  @override
  void initState() {
    super.initState();
    _from = MascotPose.of(widget.state);
    if (widget._runs) _ticker.start();
  }

  @override
  void didUpdateWidget(MascotView old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state) {
      _from = _shown ?? _currentPose(old.state);
      _blendFrom = 0;
    }
    if (widget._runs && !_ticker.isActive) _ticker.start();
    if (!widget._runs && _ticker.isActive) _ticker.stop();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1) * widget.speed;
    _last = elapsed;
    setState(() {
      _t += dt;
      if (_blendFrom < 1) _blendFrom = math.min(1, _blendFrom + dt / 0.38);
      final goal = widget.talking ? 1.0 : 0.0;
      _talk += (goal - _talk) * math.min(1, dt * 12);
      if (_t >= _nextBlink) {
        _blinkStart = _t;
        _nextBlink = _t + 2.2 + _rnd.nextDouble() * 3.8;
      }
    });
  }

  /// Feet on the ground between two hops: the body gives.
  static double _squash(double hop) => 0.12 * math.pow(1 - hop, 4);

  /// The live pose of [s] at the current time (key pose + its motion).
  MascotPose _currentPose(MascotState s) {
    var p = MascotPose.of(s);
    final t = _t;
    final breathe = math.sin(t * 2 * math.pi / 3.2);
    switch (s) {
      case MascotState.waving:
        final w = math.sin(t * 2 * math.pi * 1.6);
        p = p.copyWith(handR: p.handR + Offset(w * 5, -w.abs() * 2), tilt: p.tilt + w * 0.02);
      case MascotState.hyped:
        final hop = math.sin(t * 2 * math.pi * 1.8).abs();
        p = p.copyWith(lift: hop * 7, stretch: p.stretch * (0.4 + hop) - _squash(hop), handL: p.handL + Offset(0, -hop * 3), handR: p.handR + Offset(0, -hop * 3));
      case MascotState.pr:
        final hop = math.sin(t * 2 * math.pi * 1.4).abs();
        p = p.copyWith(lift: hop * 10, stretch: p.stretch * (0.3 + hop) - _squash(hop), tilt: math.sin(t * 2 * math.pi * 0.7) * 0.06);
      case MascotState.rankUp:
        final hop = math.sin(t * 2 * math.pi * 1.2).abs();
        p = p.copyWith(lift: 3 + hop * 6, stretch: p.stretch * (0.5 + hop) - _squash(hop));
      case MascotState.watching:
        p = p.copyWith(pupilX: p.pupilX + math.sin(t * 2 * math.pi * 0.25) * 0.25, handR: p.handR + Offset(0, math.sin(t * 2 * math.pi * 0.9) * 1.5));
      case MascotState.sleepy:
        p = p.copyWith(tilt: p.tilt + breathe * 0.04, stretch: p.stretch + breathe * 0.03);
      case MascotState.thinking:
        p = p.copyWith(tilt: p.tilt + math.sin(t * 2 * math.pi * 0.4) * 0.025);
      default:
        p = p.copyWith(stretch: p.stretch + breathe * 0.02, lift: p.lift + (breathe + 1) * 0.4);
    }
    // Blink (not while sleeping or squinting with joy).
    if (_blinkStart >= 0 && s != MascotState.sleepy) {
      final b = (_t - _blinkStart) / 0.16;
      if (b < 1) p = p.copyWith(eyeOpen: p.eyeOpen * (1 - math.sin(b * math.pi)).clamp(0.0, 1.0));
    }
    return p;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.outfit != null) return _build(context, widget.outfit!);
    return ValueListenableBuilder<MascotOutfit>(valueListenable: spotterWardrobe, builder: (context, o, _) => _build(context, o));
  }

  Widget _build(BuildContext context, MascotOutfit outfit) {
    final still = !widget._runs || reduceMotion(context);
    final rank = widget.rankColor ?? Theme.of(context).colorScheme.primary;
    if (still) {
      return AnimatedSwitcher(
        duration: widget._runs ? Motion.medium : Duration.zero,
        child: SizedBox.square(
          key: ValueKey((widget.state, widget.talking, outfit)),
          dimension: widget.size,
          child: CustomPaint(painter: MascotPainter(concept: widget.concept, pose: MascotPose.of(widget.state), rankColor: rank, talk: widget.talking ? 0.5 : 0, outfit: outfit)),
        ),
      );
    }
    final target = _currentPose(widget.state);
    final k = Motion.enter.transform(_blendFrom);
    final pose = _blendFrom >= 1 ? target : MascotPose.lerp(_from, target, k);
    _shown = pose;
    // Syllable beats: two incommensurate sines, clipped, so the mouth opens and shuts irregularly (~6 per second).
    final beat = (math.sin(_t * 2 * math.pi * 5.3) * 0.6 + math.sin(_t * 2 * math.pi * 2.9 + 1) * 0.4).clamp(0.0, 1.0);
    final talk = _talk * (0.25 + 0.75 * beat);
    // New clothes cross-fade onto the same moving body.
    return RepaintBoundary(
      child: Swap(
        id: (widget.concept, outfit),
        sized: false,
        alignment: Alignment.center,
        child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: MascotPainter(concept: widget.concept, pose: pose, rankColor: rank, effectT: (_t / 1.6) % 1, talk: talk, outfit: outfit),
        ),
      )),
    );
  }
}
