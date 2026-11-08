import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../motion.dart';

/// Press feedback for everything tappable: it scales down a little while pressed ([scale], ~0.97) and, for meaningful actions, gives a
/// light haptic. Under Reduce Motion there is no scale. Tap targets are the caller's size: keep them ≥ 44 pt.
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

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return widget.child;
    final animate = !reduceMotion(context);
    Widget out = GestureDetector(
      behavior: widget.behavior,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.lightImpact();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down && animate ? widget.scale : 1,
        duration: Motion.fast,
        curve: Motion.enter,
        child: widget.child,
      ),
    );
    if (widget.semanticLabel != null || widget.onTap != null) {
      out = Semantics(button: true, enabled: true, label: widget.semanticLabel, child: out);
    }
    return out;
  }
}
