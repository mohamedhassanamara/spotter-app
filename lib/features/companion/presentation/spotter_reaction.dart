import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../application/companion_controller.dart';
import '../domain/companion.dart';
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
  });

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
    final line = spot.line;
    final tone = toneFor(widget.event, widget.situation);
    final pose = spot.reaction ?? widget.restingPose ?? stateFor(widget.event, tone);
    return Row(
      key: ValueKey('spotter-reaction-${widget.event.name}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: ctrl.repeatLast,
          child: MascotView(concept: settings.character, state: pose, size: widget.size, talking: spot.talking, rankColor: widget.rankColor),
        ),
        const SizedBox(width: 2),
        Expanded(
          child: AnimatedSwitcher(
            duration: motion(context, Motion.medium),
            switchInCurve: Motion.enter,
            switchOutCurve: Motion.exit,
            layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
            child: line == null
                ? SizedBox(key: const ValueKey('none'), height: widget.size * 0.7)
                : ConstrainedBox(
                    key: ValueKey('bubble-${spot.seq}'),
                    constraints: BoxConstraints(minHeight: widget.size * 0.55),
                    child: SpotterBubble(text: line.text, tail: AxisDirection.left, maxLines: widget.maxLines, onTap: ctrl.dismiss),
                  ),
          ),
        ),
      ],
    );
  }
}
