import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme/app_theme.dart';
import 'pressable.dart';
import 'smooth.dart';

enum SButtonVariant { primary, secondary, text, destructive }

/// The button: primary (mint, dark text), secondary (raised, white text), text (mint text) or destructive (red text on raised).
/// Rounded 16 pt, ≥ 48 pt tall (44 when [compact]), scales down on press, light haptic on tap.
class SButton extends StatelessWidget {
  const SButton({
    super.key,
    required this.label,
    this.icon,
    this.trailingIcon,
    this.onPressed,
    this.variant = SButtonVariant.primary,
    this.expand = true,
    this.busy = false,
    this.compact = false,
    this.haptic = true,
    this.background,
  });

  final String label;
  final IconData? icon;
  final IconData? trailingIcon;
  final VoidCallback? onPressed;
  final SButtonVariant variant;
  final bool expand;
  final bool busy;
  final bool compact;
  final bool haptic;

  /// Overrides the variant's fill (a button on a raised surface, where the secondary fill would vanish).
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = onPressed != null && !busy;
    final (bg, fg) = switch (variant) {
      SButtonVariant.primary => (t.action, t.onAction),
      SButtonVariant.secondary => (t.raised, t.text),
      SButtonVariant.text => (Colors.transparent, t.action),
      SButtonVariant.destructive => (t.raised, t.danger),
    };
    final height = compact ? 44.0 : 54.0;
    final face = busy
        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
        // Flexible only where the width is bounded: in a Row, a ListTile's trailing slot or any other unbounded parent a Flexible makes the
        // whole button throw (and, in release, take the whole width and squeeze its neighbours into a column one letter wide).
        : LayoutBuilder(builder: (context, c) {
            final label0 = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: compact ? 15 : 17, color: fg));
            return Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[Icon(icon, size: 22, color: fg), const SizedBox(width: 8)],
              c.hasBoundedWidth ? Flexible(child: label0) : label0,
              if (trailingIcon != null) ...[const SizedBox(width: 8), Icon(trailingIcon, size: 22, color: fg)],
            ]);
          });
    // Busy and back: the label and the spinner cross-fade.
    final content = Swap(id: busy, sized: false, alignment: Alignment.center, duration: Motion.fast, child: face);
    // [expand] fills the width only where there is a bounded width to fill: in a Row or a ListTile's trailing slot it falls back to the button's
    // own size instead of throwing (the Apple Watch card's one-letter-per-line bug).
    return LayoutBuilder(builder: (context, box) {
      final fill = expand && box.hasBoundedWidth;
      return AnimatedOpacity(
        duration: motion(context, Motion.fast),
        opacity: onPressed == null ? 0.4 : 1,
        child: Pressable(
          onTap: enabled ? onPressed : null,
          haptic: haptic && variant == SButtonVariant.primary,
          semanticLabel: label,
          child: ExcludeSemantics(
            child: AnimatedContainer(
              duration: motion(context, Motion.fast),
              height: height,
              constraints: BoxConstraints(minWidth: compact ? 64 : 88),
              padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 20),
              alignment: fill ? Alignment.center : null,
              width: fill ? double.infinity : null,
              decoration: BoxDecoration(color: background ?? bg, borderRadius: BorderRadius.circular(compact ? Radii.control : Radii.button)),
              child: fill ? content : Center(widthFactor: 1, child: content),
            ),
          ),
        ),
      );
    });
  }
}

/// A round icon-only button (≥ 44 pt hit area) with a required accessibility label.
class SIconButton extends StatelessWidget {
  const SIconButton({super.key, required this.icon, required this.label, required this.onPressed, this.color, this.filled = true, this.size = 40});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: label,
      child: Pressable(
      onTap: onPressed,
      semanticLabel: label,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: filled ? t.raised : null, shape: BoxShape.circle),
            child: Icon(icon, size: size * 0.55, color: color ?? t.text),
          ),
        ),
      ),
    ));
  }
}

/// A chip / pill: a filter, a tag or a status. Selected pills are mint with dark text.
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.icon, this.selected = false, this.onTap, this.color});
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  /// Tint for a status pill (tinted background, same-color text); ignored when [selected].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tint = color;
    final bg = selected ? t.action : (tint != null ? tint.withValues(alpha: 0.16) : t.raised);
    final fg = selected ? t.onAction : (tint ?? t.text);
    final pill = AnimatedContainer(
      duration: motion(context, Motion.fast),
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(Radii.pill)),
      // Ellipsized where the width is bounded (a long label in a narrow card), natural width elsewhere.
      child: LayoutBuilder(builder: (context, c) {
        final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(color: fg, fontWeight: FontWeight.w600));
        return Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 6)],
          c.hasBoundedWidth ? Flexible(child: text) : text,
        ]);
      }),
    );
    if (onTap == null) return Center(widthFactor: 1, heightFactor: 1, child: pill);
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: SizedBox(height: 44, child: Center(widthFactor: 1, child: pill)),
    );
  }
}

class SSegment<T> {
  const SSegment(this.value, this.label, {this.key});
  final T value;
  final String label;

  /// Key of this segment's tap target (tests).
  final Key? key;
}

/// Segmented control: a raised rounded track with a mint thumb that slides to the selected segment with a spring.
class SSegmented<T> extends StatelessWidget {
  const SSegmented({super.key, required this.segments, required this.selected, required this.onChanged});
  final List<SSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final index = segments.indexWhere((s) => s.value == selected).clamp(0, segments.length - 1);
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(Radii.control)),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / segments.length;
        return Stack(children: [
          AnimatedPositioned(
            duration: motion(context, Motion.medium),
            curve: Motion.spring,
            left: w * index,
            width: w,
            top: 0,
            bottom: 0,
            child: DecoratedBox(decoration: BoxDecoration(color: t.action, borderRadius: BorderRadius.circular(Radii.control - 3))),
          ),
          Row(children: [
            for (final s in segments)
              Expanded(
                // VoiceOver says which segment is the selected one.
                child: Semantics(
                selected: s.value == selected,
                child: Pressable(
                  key: s.key,
                  haptic: true,
                  onTap: () => onChanged(s.value),
                  semanticLabel: s.label,
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: motion(context, Motion.fast),
                      style: AppType.bodyS.copyWith(fontWeight: FontWeight.w600, color: s.value == selected ? t.onAction : t.textSecondary),
                      // Many segments on a narrow screen: the label shrinks a little before it is ever cut.
                      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: FittedBox(fit: BoxFit.scaleDown, child: Text(s.label, maxLines: 1))),
                    ),
                  ),
                ),
                ),
              ),
          ]),
        ]);
      }),
    );
  }
}
