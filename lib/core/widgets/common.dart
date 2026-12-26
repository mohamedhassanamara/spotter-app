import '../domain/units.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export '../domain/format.dart';
export 'game_ui.dart';

import '../../features/companion/application/companion_controller.dart';
import '../../features/companion/rig/mascot_pose.dart';
import '../../features/companion/rig/mascot_view.dart';
import '../../features/ranks/domain/ranks.dart';
import '../../features/ranks/presentation/rank_badge.dart';
import '../../features/readiness/domain/readiness.dart';
import '../motion.dart';
import '../ui/smooth.dart';
import '../theme/app_theme.dart';
import '../ui/delight.dart';
import '../ui/overlays.dart' show showAppDialog;
import '../ui/progress.dart';
import '../ui/surfaces.dart' show IconChip;
import 'game_ui.dart';

/// Renders an [AsyncValue] with consistent loading and error states.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({super.key, required this.value, required this.builder, this.loading});

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    // A reload keeps showing what is there until the new data arrives (it used to fall back to the skeleton after every change).
    final Widget body = value.when(
      skipLoadingOnReload: true,
      data: (d) => KeyedSubtree(key: const ValueKey('async-data'), child: builder(d)),
      loading: () => KeyedSubtree(key: const ValueKey('async-loading'), child: loading ?? const SkeletonList()),
      error: (e, st) => Center(
        key: const ValueKey('async-error'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconChip(icon: Icons.error_outline_rounded, color: AppColors.danger, size: 56),
            const SizedBox(height: 14),
            Text('Something went wrong', textAlign: TextAlign.center, style: AppType.title),
            const SizedBox(height: 6),
            Text('$e', textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
          ]),
        ),
      ),
    );
    // The skeleton dissolves into the content: no pop when the data arrives.
    return AnimatedSwitcher(
      duration: motion(context, Motion.medium),
      switchInCurve: Motion.enter,
      switchOutCurve: Motion.exit,
      // A state can flip back and forth inside one fade (loading → data → loading → data): two fading copies of one state would
      // carry the same key, so only the newest is kept.
      layoutBuilder: (current, previous) {
        final seen = <Key?>{current?.key};
        final fading = [
          for (final w in previous.reversed)
            if (seen.add(w.key)) w,
        ].reversed;
        return Stack(alignment: Alignment.topCenter, fit: StackFit.passthrough, children: [...fading, ?current]);
      },
      child: body,
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SectionLabel(title, trailing: trailing);
}

/// Layered card (see [GameCard]). [borderColor] becomes the accent border.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(18), this.color, this.borderColor});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) =>
      GameCard(onTap: onTap, padding: padding, fill: color, accent: borderColor, child: child);
}

class EmptyState extends ConsumerWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message = '', this.action});

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spotter = ref.watch(currentCompanionSettingsProvider);
    final chip = IconChip(icon: icon, color: AppColors.primary, size: spotter.enabled ? 38 : 76, iconSize: spotter.enabled ? 20 : 34);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Spotter pops in with what is missing (without Spotter, the icon alone), then the words rise into place.
            PopIn(
              child: spotter.enabled
                  ? Stack(clipBehavior: Clip.none, children: [
                      MascotView(concept: spotter.character, state: MascotState.idle, size: 104),
                      Positioned(right: -10, bottom: -2, child: DecoratedBox(decoration: BoxDecoration(color: AppColors.background, shape: BoxShape.circle), child: chip)),
                    ])
                  : chip,
            ),
            const SizedBox(height: 18),
            FadeUp(
              delay: const Duration(milliseconds: 90),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: AppType.titleL.copyWith(fontSize: 21), textAlign: TextAlign.center),
                if (message.isNotEmpty) const SizedBox(height: 8),
                if (message.isNotEmpty) Text(message, style: AppType.body.copyWith(fontSize: 15, color: AppColors.textSecondary), textAlign: TextAlign.center),
                if (action != null) ...[const SizedBox(height: 20), action!],
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

Color bandColor(ReadinessBand? band) => switch (band) {
      ReadinessBand.green => AppColors.green,
      ReadinessBand.yellow => AppColors.yellow,
      ReadinessBand.red => AppColors.red,
      null => AppColors.textSecondary,
    };

Color tierColor(Tier tier) => tierColors[tier.index];

/// The tier's two colours as a gradient (lighter → deeper).
LinearGradient tierGradient(Tier tier, {AlignmentGeometry begin = Alignment.topLeft, AlignmentGeometry end = Alignment.bottomRight, double alpha = 1}) {
  final g = tierGradients[tier.index];
  return LinearGradient(begin: begin, end: end, colors: [g.$1.withValues(alpha: alpha), g.$2.withValues(alpha: alpha)]);
}

/// Pill showing a rank label in its tier colour.
class TierBadge extends StatelessWidget {
  const TierBadge(this.score, {super.key, this.large = false});
  final RankScore? score;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final s = score;
    final color = s == null ? AppColors.unranked : tierColor(s.tier);
    return Container(
      padding: EdgeInsets.fromLTRB(large ? 8 : 6, large ? 4 : 3, large ? 14 : 10, large ? 4 : 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Swap(id: s?.label ?? '', sized: false, alignment: Alignment.center, child: RankBadge(score: s, size: BadgeSize.small, width: large ? 26 : 20, animate: false)),
          const SizedBox(width: 6),
          RollingText(
            s?.label ?? 'Unranked',
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: large ? 16 : 13),
          ),
        ],
      ),
    );
  }
}

/// The old name of [SProgressBar] (one bar for the whole app: slim, fully rounded, animated fill).
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, this._color, this.height = 8});
  final double value;
  final Color? _color;
  Color get color => _color ?? AppColors.primary;
  final double height;

  @override
  Widget build(BuildContext context) => SProgressBar(value: value, color: color, height: height.clamp(6.0, 8.0));
}

/// Small labelled number.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.icon, this.color});
  final String label;
  final String value;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          if (icon != null) ...[Icon(icon, size: 16, color: color ?? AppColors.textSecondary), const SizedBox(width: 4)],
          Flexible(child: Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 13), overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 4),
        RollingText(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color ?? AppColors.textPrimary)),
      ],
    );
  }
}

/// Large − value + control for one-handed entry between sets.
class StepperField extends StatelessWidget {
  const StepperField({
    super.key,
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
    this.onTapValue,
    this.unit,
  });

  final String label;
  final String value;
  final String? unit;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback? onTapValue;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(
          children: [
            _RoundButton(icon: Icons.remove_rounded, onTap: onMinus),
            Expanded(
              child: InkWell(
                onTap: onTapValue,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    Text(value, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
                    if (unit != null) Text(unit!, style: TextStyle(color: AppColors.textSecondary)),
                  ]),
                ),
              ),
            ),
            _RoundButton(icon: Icons.add_rounded, onTap: onPlus),
          ],
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 64,
      child: FilledButton.tonal(
        onPressed: onTap,
        style: FilledButton.styleFrom(padding: EdgeInsets.zero, shape: const CircleBorder(), minimumSize: const Size(64, 64)),
        child: Icon(icon, size: 30),
      ),
    );
  }
}

/// Prompts for a number with a numeric keyboard. Returns null if cancelled.
Future<double?> promptNumber(BuildContext context, {required String title, double? initial, String? suffix, bool decimal = true, String? message}) =>
    showAppDialog<double>(
      context: context,
      builder: (_) => _PromptDialog(
        title: title,
        initial: initial == null ? '' : _trim(initial),
        message: message,
        action: 'OK',
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        suffix: suffix,
        parse: (v) => double.tryParse(v.replaceAll(',', '.')),
      ),
    );

/// [promptNumber] for a weight: shown and typed in the lifter's unit, given and returned in kg. Unchanged text returns [initial] itself.
Future<double?> promptWeight(BuildContext context, {required String title, double? initial, String? message}) async {
  final shown = initial == null ? null : double.parse(formatKg(initial));
  final v = await promptNumber(context, title: title, initial: shown, suffix: unitLabel, message: message);
  return v == null ? null : (v == shown ? initial : Units.stored(v));
}

Future<String?> promptText(BuildContext context, {required String title, String initial = '', String? hint, int maxLines = 1}) =>
    showAppDialog<String>(
      context: context,
      builder: (_) => _PromptDialog(
        title: title,
        initial: initial,
        hint: hint,
        maxLines: maxLines,
        action: 'Save',
        parse: (v) => v,
      ),
    );

/// Text-entry dialog that owns its controller, so the controller outlives the closing animation
/// (disposing it right after `showDialog` returned crashed while the dialog was still fading out).
class _PromptDialog<T> extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.initial,
    required this.action,
    required this.parse,
    this.message,
    this.hint,
    this.suffix,
    this.maxLines = 1,
    this.keyboardType,
  });

  final String title;
  final String initial;
  final String action;
  final T? Function(String) parse;
  final String? message;
  final String? hint;
  final String? suffix;
  final int maxLines;
  final TextInputType? keyboardType;

  @override
  State<_PromptDialog<T>> createState() => _PromptDialogState<T>();
}

class _PromptDialogState<T> extends State<_PromptDialog<T>> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(widget.parse(_controller.text));

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (widget.message != null) ...[Text(widget.message!), const SizedBox(height: 12)],
        TextField(
          controller: _controller,
          autofocus: true,
          maxLines: widget.maxLines,
          keyboardType: widget.keyboardType,
          textCapitalization: widget.keyboardType == null ? TextCapitalization.sentences : TextCapitalization.none,
          decoration: InputDecoration(hintText: widget.hint, suffixText: widget.suffix),
          onSubmitted: widget.maxLines == 1 ? (_) => _submit() : null,
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}

Future<bool> confirm(BuildContext context, {required String title, required String message, String action = 'Confirm', bool destructive = false}) async {
  final ok = await showAppDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white) : null,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

String _trim(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

String formatDuration(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  return h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}m' : '${d.inMinutes}m';
}

String formatClock(Duration d) {
  final neg = d.isNegative;
  final a = d.abs();
  final h = a.inHours, m = a.inMinutes % 60, s = a.inSeconds % 60;
  final ss = s.toString().padLeft(2, '0');
  return '${neg ? '-' : ''}${h > 0 ? '$h:${m.toString().padLeft(2, '0')}' : '$m'}:$ss';
}


/// The body of a bottom sheet: clear of the home indicator, never taller than [maxHeightFactor] of the screen, and
/// scrollable so the last row can always be scrolled fully above the home indicator. Use with `isScrollControlled: true, useSafeArea: true`.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.children, this.padding = EdgeInsets.zero, this.maxHeightFactor = 0.85, this.header});
  final List<Widget> children;
  final EdgeInsets padding;
  final double maxHeightFactor;

  /// Stays fixed above the scrolling list.
  final Widget? header;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ?header,
            Flexible(
              child: SingleChildScrollView(
                padding: padding.copyWith(bottom: padding.bottom + 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ]),
        ),
      );
}

/// One line of text that shrinks (down to [minScale] of [style]'s size, in 0.25 pt steps) before it is cut with an ellipsis.
/// Its height is always one line of the *unshrunk* style, so swapping the text never changes the layout around it.
class OneLineFit extends StatelessWidget {
  const OneLineFit(this.text, {super.key, required this.style, this.minScale = 0.8, this.textAlign = TextAlign.start});
  final String text;
  final TextStyle style;
  final double minScale;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = style.fontSize ?? 14;
    final lineHeight = scaler.scale(base) * (style.height ?? 1.25);
    return LayoutBuilder(builder: (context, c) {
      var size = base;
      final min = base * minScale;
      if (c.hasBoundedWidth && text.isNotEmpty) {
        while (size > min) {
          final p = TextPainter(
            text: TextSpan(text: text, style: style.copyWith(fontSize: size)),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          if (p.width <= c.maxWidth) break;
          size -= 0.25;
        }
      }
      return SizedBox(
        height: lineHeight,
        child: Align(
          alignment: textAlign == TextAlign.end ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, textAlign: textAlign, style: style.copyWith(fontSize: size)),
        ),
      );
    });
  }
}
