import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme/app_theme.dart';
import 'pressable.dart';

/// Selection chip. Unselected: raised surface, secondary text. Selected: mint-tinted fill (~15 %), a 1.5 pt mint border, white text and a
/// small mint check. The fill and border transition in [Motion.fast], the chip pops a little, a light haptic fires on tap.
/// 44 pt hit area, 40 pt pill, 15 pt text. With [onPressed] and no [selected] it is an action chip.
class SChip extends StatefulWidget {
  const SChip({super.key, required this.label, this.avatar, this.selected = false, this.onSelected, this.onPressed});
  final Widget label;
  final Widget? avatar;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final VoidCallback? onPressed;

  @override
  State<SChip> createState() => _SChipState();
}

class _SChipState extends State<SChip> {
  var _pop = false;

  void _tap() {
    if (widget.onSelected != null) {
      if (!reduceMotion(context)) {
        setState(() => _pop = true);
        Future<void>.delayed(Motion.fast, () {
          if (mounted) setState(() => _pop = false);
        });
      }
      widget.onSelected!(!widget.selected);
    } else {
      widget.onPressed?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = widget.onSelected != null || widget.onPressed != null;
    final sel = widget.selected;
    final pill = AnimatedContainer(
      duration: motion(context, Motion.fast),
      curve: Motion.enter,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: sel ? t.action.withValues(alpha: 0.15) : t.raised,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: sel ? t.action : Colors.transparent, width: 1.5),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (widget.avatar != null) ...[IconTheme(data: IconThemeData(size: 18, color: sel ? t.text : t.textSecondary), child: widget.avatar!), const SizedBox(width: 6)],
        DefaultTextStyle(
          style: AppType.body.copyWith(fontSize: 15, fontWeight: sel ? FontWeight.w600 : FontWeight.w500, color: sel ? t.text : t.textSecondary),
          child: widget.label,
        ),
        AnimatedSize(
          duration: motion(context, Motion.fast),
          curve: Motion.enter,
          child: sel ? Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.check_rounded, size: 18, color: t.action)) : const SizedBox.shrink(),
        ),
      ]),
    );
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Pressable(
        onTap: enabled ? _tap : null,
        haptic: true,
        child: Semantics(
          selected: sel,
          child: SizedBox(
            height: 44,
            child: Center(
              widthFactor: 1,
              child: AnimatedScale(scale: _pop ? 1.05 : 1, duration: motion(context, Motion.fast), curve: Motion.pop, child: pill),
            ),
          ),
        ),
      ),
    );
  }
}

/// A full-width option row for longer lists: title (and optional subtitle) left, a radio (single choice) or check (multiple) on the right.
class SOptionRow extends StatelessWidget {
  const SOptionRow({super.key, required this.title, this.subtitle, required this.selected, required this.onTap, this.multi = false});
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  /// A square check instead of a round radio.
  final bool multi;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      haptic: true,
      child: Semantics(
        selected: selected,
        child: AnimatedContainer(
          duration: motion(context, Motion.fast),
          curve: Motion.enter,
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? t.action.withValues(alpha: 0.15) : t.raised,
            borderRadius: BorderRadius.circular(Radii.control),
            border: Border.all(color: selected ? t.action : Colors.transparent, width: 1.5),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppType.body.copyWith(fontSize: 16, fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: t.text)),
                if (subtitle != null) Text(subtitle!, style: AppType.caption.copyWith(color: t.textSecondary, fontSize: 13)),
              ]),
            ),
            const SizedBox(width: 12),
            _Mark(selected: selected, multi: multi),
          ]),
        ),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.selected, required this.multi});
  final bool selected, multi;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AnimatedContainer(
      duration: motion(context, Motion.fast),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: multi ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: multi ? BorderRadius.circular(7) : null,
        color: selected ? t.action : Colors.transparent,
        border: Border.all(color: selected ? t.action : t.textTertiary, width: 1.5),
      ),
      child: AnimatedScale(
        scale: selected ? 1 : 0,
        duration: motion(context, Motion.fast),
        curve: selected ? Motion.spring : Motion.exit,
        child: Icon(multi ? Icons.check_rounded : Icons.circle, size: multi ? 18 : 8, color: t.onAction),
      ),
    );
  }
}

/// Step progress of a flow: one short rounded segment per step (mint for done and current, raised for upcoming) and "Step 2 of 6" in
/// small grey text. Segments fill with a short transition.
class SStepIndicator extends StatelessWidget {
  const SStepIndicator({super.key, required this.current, required this.total});

  /// Zero-based index of the current step.
  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: 'Step ${current + 1} of $total',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: motion(context, Motion.medium),
                curve: Motion.enter,
                height: 5,
                decoration: BoxDecoration(color: i <= current ? t.action : t.raised, borderRadius: BorderRadius.circular(3)),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 8),
        Text('Step ${current + 1} of $total', key: const ValueKey('step-indicator-text'), style: AppType.caption.copyWith(color: t.textSecondary)),
      ]),
    );
  }
}
