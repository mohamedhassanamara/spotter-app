import 'package:flutter/material.dart';

import '../../../core/ui/ui.dart';

/// Between Finish and the results. Saving is almost always done before anyone would notice, so this stays empty for the first moment and
/// only then says what it is doing.
class CalculatingResults extends StatelessWidget {
  const CalculatingResults({super.key});

  /// Nothing is shown before this: a loader that flashes is worse than none.
  static const patience = Duration(milliseconds: 400);

  @override
  Widget build(BuildContext context) => Scaffold(
        key: const ValueKey('calculating-results'),
        body: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: patience + Motion.quick,
            curve: Interval(patience.inMilliseconds / (patience + Motion.quick).inMilliseconds, 1),
            builder: (_, v, child) => Opacity(opacity: v, child: child),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox.square(dimension: 44, child: CircularProgressIndicator(strokeWidth: 4, color: AppColors.primary)),
              const SizedBox(height: 20),
              Text('Calculating your results', style: AppType.title),
            ]),
          ),
        ),
      );
}
