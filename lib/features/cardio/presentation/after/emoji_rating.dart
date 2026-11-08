import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/motion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/session_results.dart';

/// "How did it feel?": four large emoji buttons with their words underneath. Tapping one bounces it, gives a haptic and fades the
/// others a little. Reduce Motion: no bounce, the fade only. The words are the accessibility labels.
class EmojiRating extends StatefulWidget {
  const EmojiRating({super.key, required this.selected, required this.onSelect});
  final SessionRating? selected;
  final ValueChanged<SessionRating> onSelect;

  @override
  State<EmojiRating> createState() => _EmojiRatingState();
}

class _EmojiRatingState extends State<EmojiRating> with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35).chain(CurveTween(curve: Curves.easeOut)), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.35, end: 0.94).chain(CurveTween(curve: Curves.easeInOut)), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 0.94, end: 1.0).chain(CurveTween(curve: Curves.easeOut)), weight: 35),
  ]).animate(_bounce);

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  void _tap(SessionRating r) {
    HapticFeedback.mediumImpact();
    if (!reduceMotion(context)) _bounce.forward(from: 0);
    widget.onSelect(r);
  }

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    return Row(children: [
      for (final r in SessionRating.values)
        Expanded(
          child: Semantics(
            button: true,
            selected: widget.selected == r,
            label: r.label,
            child: ExcludeSemantics(
              child: GestureDetector(
                key: ValueKey('rate-${r.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => _tap(r),
                child: AnimatedOpacity(
                  duration: still ? Duration.zero : const Duration(milliseconds: 220),
                  opacity: widget.selected == null || widget.selected == r ? 1 : 0.4,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      AnimatedBuilder(
                        animation: _bounce,
                        builder: (_, child) => Transform.scale(scale: widget.selected == r && !still ? _scale.value : 1, child: child),
                        child: Container(
                          width: 64,
                          height: 64,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.selected == r ? AppColors.warning.withValues(alpha: 0.18) : AppColors.surfaceHigh,
                            border: Border.all(color: widget.selected == r ? AppColors.warning : AppColors.outline, width: widget.selected == r ? 2 : 1),
                          ),
                          child: Text(r.emoji, key: ValueKey('rate-emoji-${r.name}'), style: const TextStyle(fontSize: 34)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(r.label, key: ValueKey('rate-label-${r.name}'), maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: widget.selected == r ? AppColors.textPrimary : AppColors.textSecondary))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
