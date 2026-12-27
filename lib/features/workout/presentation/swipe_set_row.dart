import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../core/haptics.dart';
import '../../../core/theme/app_theme.dart';

/// iOS-style row gestures: swipe left reveals a red Delete action (a full swipe deletes at once, like Mail),
/// swipe right past a short distance fires [onSwipeRight] (complete the set) and springs back.
/// Only horizontal drags are claimed, so the page still scrolls vertically. The row follows the finger and springs back; a tick is
/// felt at the point where letting go would complete or delete (and again when the finger goes back under it).
class SwipeSetRow extends StatefulWidget {
  const SwipeSetRow({super.key, required this.id, required this.child, required this.onDelete, this.onSwipeRight});

  final int id;
  final Widget child;
  final Future<void> Function() onDelete;
  final VoidCallback? onSwipeRight;

  @override
  State<SwipeSetRow> createState() => _SwipeSetRowState();
}

class _SwipeSetRowState extends State<SwipeSetRow> with SingleTickerProviderStateMixin {
  static const double _reveal = 88;

  /// Past this to the right, letting go completes the set.
  static const double _completeAt = 56;

  /// Which action letting go would fire now: 1 complete, -1 delete, 0 none (a haptic tick each time it changes).
  int _armed = 0;
  late final AnimationController _c;
  double _width = 320;
  bool _busy = false;

  double get _dx => _c.value;

  @override
  void initState() {
    super.initState();
    _c = AnimationController.unbounded(vsync: this, duration: const Duration(milliseconds: 180));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _animateTo(double target) async {
    await _c.animateTo(target, curve: Curves.easeOut);
  }

  /// Back to rest (or to the open Delete action) on the app's spring, carrying the finger's velocity.
  Future<void> _springTo(double target, double velocity) async {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = target;
      return;
    }
    // In logical pixels: the spring is over within half a pixel.
    await _c.animateWith(SpringSimulation(Motion.springDescription, _c.value, target, velocity, tolerance: const Tolerance(distance: 0.5, velocity: 10)));
    if (mounted) _c.value = target;
  }

  /// Deleted: the row stays swiped away while the list closes over it.
  bool _deleted = false;

  Future<void> _delete() async {
    await widget.onDelete();
    _deleted = true;
  }

  /// Built again after its deletion: the set is back (undone at once), so the row slides back in.
  @override
  void didUpdateWidget(SwipeSetRow old) {
    super.didUpdateWidget(old);
    if (!_deleted) return;
    _deleted = _busy = false;
    _springTo(0, 0);
  }

  void _onUpdate(DragUpdateDetails d) {
    if (_busy) return;
    // Left is negative; right travel is limited (it only triggers an action).
    _c.value = (_c.value + d.delta.dx).clamp(-_width, 90.0);
    final armed = _dx >= _completeAt && widget.onSwipeRight != null ? 1 : (_dx <= -_width * 0.6 ? -1 : 0);
    if (armed != _armed) {
      _armed = armed;
      Haptics.select();
    }
  }

  Future<void> _onEnd(DragEndDetails d) async {
    if (_busy) return;
    final v = d.primaryVelocity ?? 0;
    _armed = 0;
    if (_dx <= -_width * 0.6 || (v < -1200 && _dx < -_reveal)) {
      _busy = true;
      Haptics.warning();
      await _animateTo(-_width);
      await _delete();
    } else if (_dx <= -_reveal * 0.5) {
      await _springTo(-_reveal, v);
    } else if (_dx >= _completeAt && widget.onSwipeRight != null) {
      widget.onSwipeRight!();
      await _springTo(0, v);
    } else {
      await _springTo(0, v);
    }
  }

  Future<void> _tapDelete() async {
    if (_busy) return;
    _busy = true;
    Haptics.warning();
    await _animateTo(-_width);
    await _delete();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      _width = box.maxWidth;
      return GestureDetector(
        key: ValueKey('swipe-row-${widget.id}'),
        behavior: HitTestBehavior.translucent,
        onHorizontalDragUpdate: _onUpdate,
        onHorizontalDragEnd: _onEnd,
        child: ClipRect(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final dx = _dx;
              return Stack(children: [
                if (dx < 0)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        width: -dx,
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(8)),
                        child: InkWell(
                          key: ValueKey('swipe-delete-${widget.id}'),
                          onTap: _tapDelete,
                          child: OverflowBox(
                            alignment: Alignment.center,
                            minWidth: 0,
                            maxWidth: _reveal,
                            child: const Column(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.delete_outline_rounded, color: Colors.white, size: 20),
                              Text('Delete', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (dx > 0)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: dx,
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                        // The check grows with the pull and is full size at the point where letting go completes the set.
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.center,
                            minWidth: 0,
                            maxWidth: 40,
                            child: Transform.scale(
                              scale: 0.5 + 0.6 * (dx / _completeAt).clamp(0.0, 1.0) + (dx >= _completeAt ? 0.15 : 0),
                              child: Icon(Icons.check_rounded, color: AppColors.onPrimary),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(offset: Offset(dx, 0), child: child),
              ]);
            },
            child: widget.child,
          ),
        ),
      );
    });
  }
}
