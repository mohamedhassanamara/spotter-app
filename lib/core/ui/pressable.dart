import 'dart:async';

import 'package:flutter/material.dart';

import '../haptics.dart';
import '../motion.dart';

/// Press feedback for everything tappable: it scales down a little while pressed ([scale], ~0.97) and springs back on release; for
/// meaningful actions it gives a light haptic. The press always shows, even on the quickest tap (it is held for [Motion.press]).
/// Under Reduce Motion there is no scale. Tap targets are the caller's size: keep them ≥ 44 pt.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.haptic = false,
    this.scale = 0.97,
    this.semanticLabel,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// A light impact on tap: set it for meaningful actions (start, complete, switch tab), not for every row.
  final bool haptic;
  final double scale;
  final String? semanticLabel;
  final HitTestBehavior behavior;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  DateTime? _downAt;
  Timer? _release;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _press() {
    _release?.cancel();
    _downAt = DateTime.now();
    if (!_down && mounted) setState(() => _down = true);
  }

  /// Lets go, but never before the press had time to show.
  void _letGo() {
    final at = _downAt;
    final held = at == null ? Motion.press : DateTime.now().difference(at);
    _release?.cancel();
    if (held >= Motion.press) {
      if (_down && mounted) setState(() => _down = false);
    } else {
      _release = Timer(Motion.press - held, () {
        if (_down && mounted) setState(() => _down = false);
      });
    }
  }

  @override
  void dispose() {
    _release?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return widget.child;
    final animate = !reduceMotion(context);
    Widget out = GestureDetector(
      behavior: widget.behavior,
      onTapDown: (_) => _press(),
      onTapUp: (_) => _letGo(),
      onTapCancel: _letGo,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) Haptics.tap();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down && animate ? widget.scale : 1,
        // Down: quick and direct. Up: the spring, with its small overshoot.
        duration: _down ? Motion.press : Motion.springDuration,
        curve: _down ? Motion.enter : Motion.spring,
        child: widget.child,
      ),
    );
    if (widget.semanticLabel != null || widget.onTap != null) {
      out = Semantics(button: true, enabled: true, label: widget.semanticLabel, child: out);
    }
    return out;
  }
}
