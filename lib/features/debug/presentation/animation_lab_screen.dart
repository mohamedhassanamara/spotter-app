import 'package:flutter/material.dart';

import '../../../core/haptics.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/game_ui.dart' show BigButton, DayDotState, DayDots, GameCard, SectionLabel;
import '../../../core/theme/flame_palette.dart';
import '../../gamification/presentation/fire_streak.dart';
import '../../gamification/presentation/flames/flame.dart';

/// Settings → Debug → Animation lab: the candidates for the streak fire, each big (300 pt), small (32 pt, as on Home) and lighting what is
/// around it. The day counter ticks for all of them at once.
class AnimationLabScreen extends StatefulWidget {
  const AnimationLabScreen({super.key});

  @override
  State<AnimationLabScreen> createState() => _AnimationLabScreenState();
}

class _AnimationLabScreenState extends State<AnimationLabScreen> {
  static const _days = [6, 7, 29, 30, 99, 100, 179, 180];

  /// Null: the flame the app has today, to compare with.
  FlameStyle? _style = FlameStyle.realistic;
  int _day = 0, _flares = 0, _run = 0, _confetti = 0;
  double _height = 300;

  late FlameController _fire = FlameController(lit: false)..light();

  void _tickUp() {
    Haptics.milestone();
    _fire.surge();
    setState(() {
      _day = (_day + 1) % _days.length;
      _flares++;
      if (_style == null) _run++;
    });
  }

  void _again() {
    final old = _fire;
    setState(() {
      _fire = FlameController(lit: false)..light();
      _run++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _fire.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = _style;
    return Scaffold(
      appBar: AppBar(title: const Text('Animation lab')),
      body: ListView(
        key: const ValueKey('animation-lab'),
        padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final s in FlameStyle.values) ...[
                Pill('${s.letter} · ${s.title}', key: ValueKey('lab-${s.letter}'), selected: s == style, onTap: () => _choose(s)),
                const SizedBox(width: 8),
              ],
              Pill('Today', key: const ValueKey('lab-today'), selected: style == null, onTap: () => _choose(null)),
            ]),
          ),
          const SizedBox(height: 6),
          Text(style?.how ?? 'What the app shows now', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          if (style == null)
            KeyedSubtree(key: ValueKey('today-$_run'), child: FireStreak(from: _days[(_day - 1) % _days.length], to: _days[_day], height: 300))
          else
            _stage(style),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: BigButton(key: const ValueKey('lab-tick'), label: 'Tick up', icon: Icons.exposure_plus_1_rounded, onPressed: _tickUp)),
            const SizedBox(width: 10),
            Expanded(child: BigButton(key: const ValueKey('lab-again'), label: 'Light again', icon: Icons.replay_rounded, color: AppColors.warning, onPressed: _again)),
          ]),
          if (style != null) ...[
            const SizedBox(height: 10),
            Row(children: [
              Text('${_height.round()} pt', style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular)),
              Expanded(child: Slider(key: const ValueKey('lab-size'), min: 32, max: 300, value: _height, onChanged: (v) => setState(() => _height = v))),
            ]),
          ],
          const SectionLabel('On Home (32 pt)'),
          for (final s in FlameStyle.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GameCard(
                accent: AppColors.warning,
                child: Row(children: [
                  StreakFlame(key: ValueKey('small-${s.letter}-$_run'), style: s, height: 32, flares: _flares, ignites: true),
                  const SizedBox(width: 12),
                  Expanded(child: RollingText('${_days[_day]}-day streak', style: AppType.title)),
                  Text(s.letter, style: AppType.title.copyWith(color: AppColors.textSecondary)),
                ]),
              ),
            ),
          const SectionLabel('Particles'),
          ParticleBurst(
            trigger: _confetti == 0 ? null : _confetti,
            count: 90,
            origin: Alignment.topCenter,
            spread: const Size(60, 10),
            spec: ParticleSpec(
              shape: ParticleShape.confetti,
              colors: [AppColors.primary, AppColors.warning, AppColors.xp, AppColors.accent, FlamePalette.hot],
              size: const (7, 14),
              life: const (1.4, 2.6),
              speed: const (260, 720),
              angle: const (-2.5, -0.64),
              spin: const (2, 9),
              gravity: 620,
              drag: 1.5,
              turbulence: 160,
              shrink: 0.1,
            ),
            child: BigButton(key: const ValueKey('lab-confetti'), label: 'Confetti', icon: Icons.celebration_rounded, onPressed: () => setState(() => _confetti++)),
          ),
        ],
      ),
    );
  }

  void _choose(FlameStyle? s) {
    if (s == _style) return;
    _style = s;
    _again();
  }

  /// The big flame, the number under it and a week card above, both lit by it.
  Widget _stage(FlameStyle style) {
    const week = [DayDotState.trained, DayDotState.rest, DayDotState.trained, DayDotState.trained, DayDotState.today, DayDotState.future, DayDotState.future];
    return Column(children: [
      FlameLight(
        fire: _fire,
        center: const Alignment(0, 2.6),
        reach: 260,
        radius: Radii.card,
        child: const GameCard(child: DayDots(states: week)),
      ),
      SizedBox(
        height: 312,
        child: Center(child: StreakFlame(key: ValueKey('big-$_run'), style: style, height: _height, controller: _fire)),
      ),
      FlameLight(
        fire: _fire,
        text: true,
        center: const Alignment(0, -2.2),
        reach: 200,
        child: SizedBox(
          width: double.infinity,
          child: Center(child: RollingText('${_days[_day]}-day streak', textKey: const ValueKey('lab-count'), style: AppType.displayL.copyWith(fontSize: 34))),
        ),
      ),
    ]);
  }
}
