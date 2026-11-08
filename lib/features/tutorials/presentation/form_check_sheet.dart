import 'package:flutter/material.dart';
import '../../../core/ui/overlays.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../router.dart';
import '../../program/domain/program_videos.dart';
import '../../program/presentation/program_video.dart';
import 'exercise_demo.dart';

/// In-workout (i): Jeff's demo for program exercises, else the GIF or photos, plus the first cues.
Future<void> showFormCheckSheet(BuildContext context, String exerciseId) {
  return showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final info = ref.watch(catalogProvider).value?[exerciseId];
        final video = ref.watch(programVideosProvider).value?[exerciseId];
        return SafeArea(top: false, child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(info?.name ?? exerciseId, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              // The 3D GIF loops first; Jeff's demo is one tap away for program exercises.
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: ExerciseDemo(exerciseId: exerciseId, targets: info?.targets ?? MuscleTargets.empty, compact: true),
                ),
              ),
              if (video != null) _JeffDemoButton(video: video),
              if (info != null && info.instructions.isNotEmpty) ...[
                const SizedBox(height: 14),
                for (final step in info.instructions.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('•  ', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w900)),
                      Expanded(child: Text(step, style: const TextStyle(height: 1.35))),
                    ]),
                  ),
              ],
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.push(Routes.exercise(exerciseId));
                },
                icon: const Icon(Icons.smart_display_rounded),
                label: const Text('Exercise page'),
              ),
            ],
          ),
        ));
      },
    ),
  );
}

/// "Watch Jeff's demo": reveals the embedded video under the GIF.
class _JeffDemoButton extends StatefulWidget {
  const _JeffDemoButton({required this.video});
  final ProgramVideo video;

  @override
  State<_JeffDemoButton> createState() => _JeffDemoButtonState();
}

class _JeffDemoButtonState extends State<_JeffDemoButton> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: _open
            ? ProgramVideoPlayer(video: widget.video)
            : FilledButton.tonalIcon(
                key: const ValueKey('watch-jeff'),
                onPressed: () => setState(() => _open = true),
                icon: const Icon(Icons.smart_display_rounded),
                label: const Text("Watch Jeff's demo"),
              ),
      );
}
