import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../application/companion_controller.dart';
import '../domain/companion.dart';
import '../domain/message_library.dart';
import '../rig/mascot_pose.dart';
import '../rig/mascot_view.dart';
import 'spotter_strip.dart' show SpotterBubble;

/// Spotter reacting on a screen (the after-workout steps, Home): says [event] once when the screen appears, then holds
/// the event's pose. The bubble sits beside the mascot; with [fallback], that event is said when [event] has nothing
/// left to say.
class SpotterReaction extends ConsumerStatefulWidget {
  const SpotterReaction({
    super.key,
    required this.event,
    this.fallback,
    this.values = const {},
    this.situation = const CompanionSituation(),
    this.size = 64,
    this.rankColor,
    this.restingPose,
    this.maxLines = 3,
    this.speak = true,
    this.held,
    this.onMascotTap,
  });

  /// Tapping Spotter itself (Home: its settings sheet). Null: it says its line again.
  final VoidCallback? onMascotTap;

  final CompanionEvent event;
  final CompanionEvent? fallback;
  final Map<String, String> values;
  final CompanionSituation situation;
  final double size;
  final Color? rankColor;

  /// The pose after the line is done (default: the event's own pose).
  final MascotState? restingPose;
  final int maxLines;

  /// False: the mascot only (the line was already said, e.g. Home's greeting earlier today).
  final bool speak;

  /// A line that stays in the bubble (Home's line of the day); with [speak], it is the line spoken.
  final CompanionLine? held;

  @override
  ConsumerState<SpotterReaction> createState() => _SpotterReactionState();
}

class _SpotterReactionState extends ConsumerState<SpotterReaction> {
  @override
  void initState() {
    super.initState();
    if (!widget.speak) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.held != null) {
        await ref.read(companionProvider.notifier).sayLine(widget.held!);
        return;
      }
      // The library may still be loading on a cold start.
      await ref.read(messageLibraryProvider.future);
      if (!mounted) return;
      final c = ref.read(companionProvider.notifier);
      final said = await c.say(widget.event, values: widget.values, situation: widget.situation);
      if (said == null && widget.fallback != null && mounted) {
        await c.say(widget.fallback!, values: widget.values, situation: widget.situation);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(currentCompanionSettingsProvider);
    if (!settings.enabled) return const SizedBox.shrink();
    final spot = ref.watch(companionProvider);
    final ctrl = ref.read(companionProvider.notifier);
    final line = widget.held ?? spot.line;
    final tone = toneFor(widget.event, widget.situation);
    final pose = spot.reaction ?? widget.restingPose ?? stateFor(widget.event, tone);
    // Its own (transparent) Material: on the rank screens it floats in a Stack above the screen's Scaffold, where text
    // without one gets Flutter's yellow "no Material" underline.
    return Material(
      type: MaterialType.transparency,
      child: Row(
        key: ValueKey('spotter-reaction-${widget.event.name}'),
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: widget.onMascotTap ?? (widget.held != null ? () => ctrl.sayLine(widget.held!) : ctrl.repeatLast),
            child: MascotView(concept: settings.character, state: pose, size: widget.size, talking: spot.talking, rankColor: widget.rankColor),
          ),
          const SizedBox(width: 2),
          Expanded(
            // The bubble's height follows its line instead of jumping.
            child: SmoothSize(alignment: Alignment.centerLeft, child: AnimatedSwitcher(
              duration: motion(context, Motion.medium),
              switchInCurve: Motion.enter,
              switchOutCurve: Motion.exit,
              layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
              child: line == null
                  ? SizedBox(key: const ValueKey('none'), height: widget.size * 0.7)
                  : ConstrainedBox(
                      key: ValueKey(widget.held != null ? 'bubble-held' : 'bubble-${spot.seq}'),
                      constraints: BoxConstraints(minHeight: widget.size * 0.55),
                      child: SpotterBubble(
                        text: line.text,
                        tail: AxisDirection.left,
                        maxLines: widget.maxLines,
                        onTap: widget.held != null ? ctrl.repeatLast : ctrl.dismiss,
                      ),
                    ),
            )),
          ),
        ],
      ),
    );
  }
}
