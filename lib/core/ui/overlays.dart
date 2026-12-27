import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme/app_theme.dart';
import 'controls.dart';

/// Sheets slide up on a spring ([Motion.springSheet]) and leave in [Motion.medium]. Same arguments as `showModalBottomSheet`.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool showDragHandle = true,
  // The root navigator: the sheet opens above the tab bar, never underneath it.
  bool useRootNavigator = true,
  Color? backgroundColor,
  BoxConstraints? constraints,
}) {
  return showModalBottomSheet<T>(
    context: context,
    builder: (ctx) => SafeArea(top: false, child: builder(ctx)),
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    showDragHandle: showDragHandle,
    useRootNavigator: useRootNavigator,
    backgroundColor: backgroundColor,
    constraints: constraints,
    sheetAnimationStyle: reduceMotion(context)
        ? AnimationStyle.noAnimation
        : AnimationStyle(duration: Motion.slow, reverseDuration: Motion.medium, curve: Motion.springSheet, reverseCurve: Motion.exit),
  );
}

/// The content frame of a sheet: an optional title that stays put with a Close beside it (pulling it down closes too, however long the content is),
/// content that scrolls when tall, bottom safe area.
class AppSheet extends StatelessWidget {
  const AppSheet({super.key, this.title, this.subtitle, required this.children, this.maxHeightFactor = 0.85});
  final String? title;
  final String? subtitle;
  final List<Widget> children;
  final double maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mq = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: mq.size.height * maxHeightFactor),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null)
          Padding(
            padding: EdgeInsets.fromLTRB(t.screenMargin, 0, t.screenMargin - 8, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title!, style: AppType.titleL.copyWith(fontSize: 22)),
                    if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle!, style: AppType.bodyS.copyWith(color: t.textSecondary))),
                  ]),
                ),
              ),
              IconButton(key: const ValueKey('sheet-close'), tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: t.textSecondary)),
            ]),
          ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 16 + mq.viewPadding.bottom + mq.viewInsets.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (title == null && subtitle != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(subtitle!, style: AppType.bodyS.copyWith(color: t.textSecondary))),
              ...children,
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Dialogs fade and scale in from 94 % ([Motion.medium]).
Future<T?> showAppDialog<T>({required BuildContext context, required WidgetBuilder builder, bool barrierDismissible = true}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    transitionDuration: motion(context, Motion.medium),
    pageBuilder: (ctx, _, _) => builder(ctx),
    transitionBuilder: (ctx, a, _, child) {
      final curved = CurvedAnimation(parent: a, curve: Motion.enter, reverseCurve: Motion.exit);
      return FadeTransition(opacity: curved, child: ScaleTransition(scale: Tween<double>(begin: 0.94, end: 1).animate(curved), child: child));
    },
  );
}

/// A dialog: title, message, and actions as buttons (the last one is the primary action).
class AppDialog extends StatelessWidget {
  const AppDialog({super.key, required this.title, this.message, this.content, required this.actions, this.stacked = false});
  final String title;
  final String? message;
  final Widget? content;
  final List<Widget> actions;

  /// The actions are full-width buttons one above the other (long labels never truncate), in the order given.
  final bool stacked;

  /// Cancel + a confirm action.
  static Widget cancelAction(BuildContext context, {String label = 'Cancel'}) =>
      SButton(label: label, variant: SButtonVariant.secondary, compact: true, onPressed: () => Navigator.of(context).pop(false));

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Dialog(
      backgroundColor: t.raised,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.card + 4)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: AppType.titleL.copyWith(fontSize: 20)),
          if (message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(message!, style: AppType.body.copyWith(color: t.textSecondary))),
          if (content != null) Padding(padding: const EdgeInsets.only(top: 12), child: content),
          const SizedBox(height: 20),
          if (stacked)
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              actions[i],
            ]
          else
            Row(children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: actions[i]),
              ],
            ]),
        ]),
      ),
    );
  }
}

/// A snackbar in the new style (floating above the tab bar; an optional action in mint).
void showAppSnack(BuildContext context, String message, {String? actionLabel, VoidCallback? onAction, Duration duration = const Duration(seconds: 4)}) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: duration,
      action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
    ));
}
