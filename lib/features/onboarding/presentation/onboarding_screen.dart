import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/units.dart';
import '../../../core/domain/weight_step.dart';
import '../../../core/platform/platform_words.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../cardio/data/health_access.dart';
import '../../companion/rig/mascot_pose.dart';
import '../../companion/rig/mascot_view.dart';
import '../../program/data/starter_plan_installer.dart';
import '../../program/presentation/plan_picker.dart';
import '../../workout/presentation/workout_actions.dart';

/// The first launch: meet Spotter, body weight, a plan, two permissions, first workout. Five screens, four of them one tap long.
/// A barbell runs along the top; every step you finish slides a plate on it.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

enum _Step { meet, weight, plan, access, ready }

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  _Step _step = _Step.meet;
  bool _forward = true;

  double _kg = 75;
  bool _weightTouched = false;
  int _days = 3;
  bool _dumbbells = false;
  bool _ownPlan = false;

  bool? _health; // null: not asked
  bool _healthBusy = false;
  bool? _alerts;
  bool _leaving = false;

  void _go(_Step s) {
    FocusScope.of(context).unfocus();
    setState(() {
      _forward = s.index > _step.index;
      _step = s;
    });
  }

  void _next() => _go(_Step.values[_step.index + 1]);
  void _back() => _go(_Step.values[_step.index - 1]);

  Future<void> _connectHealth() async {
    setState(() => _healthBusy = true);
    var ok = false;
    try {
      ok = await ref.read(healthSourceProvider).requestPermissions();
      if (ok) {
        await ref.read(cardioHealthAccessProvider).ensure();
        await ref.read(settingsControllerProvider).setHealthRequested(true);
        await ref.read(healthSyncProvider.notifier).sync();
      }
    } catch (_) {
      ok = false; // Health is missing or refuses: the app works without it.
    }
    if (mounted) {
      setState(() {
        _healthBusy = false;
        _health = ok;
      });
    }
  }

  Future<void> _askAlerts() async {
    final ok = await ref.read(notificationServiceProvider).requestPermission();
    if (mounted) setState(() => _alerts = ok);
  }

  /// Everything is written at the end, in one go: closing the app half-way starts over with nothing half-done.
  Future<void> _finish({required bool train}) async {
    if (_leaving) return;
    setState(() => _leaving = true);
    final db = ref.read(databaseProvider);
    final now = ref.read(clockProvider)();
    final hasHealthWeight = ref.read(healthSyncProvider).lastResult?.bodyMass != null;
    if (_weightTouched && !hasHealthWeight) await ref.read(bodyWeightRepositoryProvider).addManual(_kg);
    if (!_ownPlan && (await db.getSetting(StarterPlanInstaller.chosenKey)) == null) {
      await StarterPlanInstaller(db).install(PlanPicker(days: _days, dumbbells: _dumbbells, onDays: (_) {}, onDumbbells: (_) {}).plan, now: now);
    }
    if (train) {
      final routine = _ownPlan ? null : (await ref.read(routineRepositoryProvider).watchRoutines().first).firstOrNull;
      await prepareWorkout(ref.read, routine: routine);
    }
    await ref.read(settingsControllerProvider).setOnboarded(true);
    // The router leaves for Today by itself; the workout opens on top of it.
    if (train) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = rootNavigatorKey.currentContext;
        if (c != null && c.mounted) GoRouter.of(c).push(Routes.workout);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final page = switch (_step) {
      _Step.meet => _meet(t),
      _Step.weight => _weight(t),
      _Step.plan => _plan(t),
      _Step.access => _access(t),
      _Step.ready => _ready(t),
    };
    return PopScope(
      canPop: _step == _Step.meet,
      onPopInvokedWithResult: (did, _) {
        if (!did) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 56,
              child: Row(children: [
                SizedBox(
                  width: 56,
                  child: AnimatedOpacity(
                    duration: motion(context, Motion.quick),
                    opacity: _step == _Step.meet ? 0 : 1,
                    child: IgnorePointer(
                      ignoring: _step == _Step.meet,
                      child: IconButton(key: const ValueKey('onboarding-back'), tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded), onPressed: _back),
                    ),
                  ),
                ),
                Expanded(child: LoadingBar(loaded: _step.index, total: _Step.values.length - 1, height: 40, label: 'Step ${_step.index + 1} of ${_Step.values.length}')),
              ]),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: motion(context, Motion.medium),
                switchInCurve: Motion.enter,
                switchOutCurve: Motion.exit,
                transitionBuilder: (child, a) {
                  final mine = child.key == ValueKey(_step);
                  final from = Offset((mine == _forward ? 1 : -1) * 0.12, 0);
                  return FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: reduceMotion(context) ? Offset.zero : from, end: Offset.zero).animate(a), child: child));
                },
                child: KeyedSubtree(key: ValueKey(_step), child: page),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// A title in large letters, one sentence, the content, and the buttons where the thumb is.
  Widget _page({required String title, String? text, required Widget child, required List<Widget> actions, Widget? hero}) {
    final t = context.tokens;
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 16, 24, 24), children: [
          ?hero,
          // A title this size needs no more than a little enlarging; the sentences follow the system fully.
          MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: Text(title, style: AppType.displayXL.copyWith(fontSize: 48, height: 0.98, color: t.text))),
          if (text != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(text, style: AppType.body.copyWith(fontSize: 18, height: 1.35, color: t.textSecondary))),
          const SizedBox(height: 32),
          child,
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: actions),
      ),
    ]);
  }

  Widget _later(String label, VoidCallback onTap, Key key) => SizedBox(height: 48, child: TextButton(key: key, onPressed: onTap, child: Text(label)));

  Widget _meet(SpotterTokens t) => Column(children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Center(
                    child: PopIn(
                      child: MascotView(concept: MascotConcept.blob, state: MascotState.waving, size: (box.maxHeight * (MediaQuery.textScalerOf(context).scale(10) > 12 ? 0.3 : 0.42)).clamp(110, 260)),
                    ),
                  ),
                  const SizedBox(height: 28),
                  FadeUp(delay: const Duration(milliseconds: 180), child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: Text("I'm Spotter.\nI count, you lift.", style: AppType.displayXL.copyWith(color: t.text)))),
                  const SizedBox(height: 14),
                  FadeUp(
                    delay: const Duration(milliseconds: 280),
                    child: Text("I tell you what to load, remember every set, and say so when it's too heavy.", style: AppType.body.copyWith(fontSize: 18, height: 1.35, color: t.textSecondary)),
                  ),
                ]),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            BigButton(key: const ValueKey('onboarding-start'), label: 'Get started', onPressed: _next),
            _later('I have a Spotter file', () => context.push(Routes.importSpotter), const ValueKey('onboarding-import')),
          ]),
        ),
      ]);

  Widget _weight(SpotterTokens t) => _page(
        title: 'How much do you weigh?',
        text: 'Your rank compares what you lift with what you weigh.',
        actions: [
          BigButton(
            key: const ValueKey('onboarding-next'),
            label: 'Next',
            onPressed: () {
              _weightTouched = true;
              _next();
            },
          ),
          _later('Skip', () {
            _weightTouched = false;
            _next();
          }, const ValueKey('onboarding-skip')),
        ],
        child: Column(children: [
          Pressable(
            key: const ValueKey('onboarding-weight'),
            onTap: () async {
              final v = await promptWeight(context, title: 'Body weight', initial: _kg);
              if (v != null && v >= 30 && v <= 220) setState(() => _kg = v);
            },
            semanticLabel: '${formatKg(_kg)} $unitLabel. Tap to type',
            child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(formatKg(_kg), textScaler: TextScaler.noScaling, style: AppType.displayXL.copyWith(fontSize: 104, color: t.text)),
              const SizedBox(width: 8),
              Text(unitLabel, style: AppType.titleL.copyWith(color: t.textSecondary)),
            ]),
          ),
          const SizedBox(height: 20),
          WeightRuler(key: ValueKey('ruler-$unitLabel'), kg: _kg, onChanged: (v) => setState(() => _kg = v)),
          const SizedBox(height: 28),
          SizedBox(
            width: 200,
            child: SSegmented<WeightUnit>(
              segments: const [SSegment(WeightUnit.kg, 'kg', key: ValueKey('unit-kg')), SSegment(WeightUnit.lb, 'lb', key: ValueKey('unit-lb'))],
              selected: Units.weight,
              onChanged: (u) async {
                await ref.read(settingsControllerProvider).setWeightUnit(u);
                if (mounted) setState(() => _kg = Units.lb ? Units.stored(Units.shown(_kg).roundToDouble()) : (_kg * 2).round() / 2);
              },
            ),
          ),
        ]),
      );

  Widget _plan(SpotterTokens t) => _page(
        title: 'How many days a week?',
        actions: [
          BigButton(
            key: const ValueKey('onboarding-next'),
            label: 'Use this plan',
            onPressed: () {
              _ownPlan = false;
              _next();
            },
          ),
          _later("I'll make my own", () {
            _ownPlan = true;
            _next();
          }, const ValueKey('onboarding-own-plan')),
        ],
        child: PlanPicker(
          days: _days,
          dumbbells: _dumbbells,
          onDays: (d) => setState(() => _days = d),
          onDumbbells: (v) => setState(() => _dumbbells = v),
        ),
      );

  Widget _access(SpotterTokens t) => _page(
        title: 'Two things I can use',
        text: 'Both are optional. You can change your mind in Settings.',
        actions: [BigButton(key: const ValueKey('onboarding-next'), label: _health == null && _alerts == null ? 'Not now' : 'Next', onPressed: _healthBusy ? null : _next)],
        child: Column(children: [
          _Access(
            key: const ValueKey('access-health'),
            title: PlatformWords.health,
            text: 'I read sleep, heart rate and body weight to see how rested you are, and save your workouts there. It all stays on this ${PlatformWords.device}.',
            granted: _health,
            busy: _healthBusy,
            refused: 'Not connected. Everything else works without it.',
            onTap: _connectHealth,
          ),
          _Access(
            key: const ValueKey('access-alerts'),
            title: 'Rest timer alerts',
            text: 'A buzz when your rest is over, even with the phone in your pocket. And a word when your streak is about to end.',
            granted: _alerts,
            refused: 'Alerts are off. The timer still runs in the app.',
            onTap: _askAlerts,
          ),
        ]),
      );

  Widget _ready(SpotterTokens t) {
    final plan = PlanPicker(days: _days, dumbbells: _dumbbells, onDays: (_) {}, onDumbbells: (_) {}).plan;
    final day = plan.days.first;
    return _page(
      hero: const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(bottom: 12), child: MascotView(concept: MascotConcept.blob, state: MascotState.hyped, size: 120))),
      title: _ownPlan ? "You're set." : '${day.name} is ready.',
      text: _ownPlan
          ? 'Start empty and add exercises as you go. I keep it as a plan if you like it.'
          : 'Start light. After the first set I know enough to tell you what comes next.',
      actions: [
        BigButton(key: const ValueKey('onboarding-train'), label: 'Start first workout', busy: _leaving, onPressed: () => _finish(train: true)),
        _later('Look around first', () => _finish(train: false), const ValueKey('onboarding-look')),
      ],
      child: _ownPlan
          ? const SizedBox.shrink()
          : Column(children: [
              for (final e in day.exercises)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.outline))),
                  child: Row(children: [
                    Expanded(child: Text(e.name, style: AppType.title.copyWith(color: t.text))),
                    Text('${e.sets} × ${e.min}–${e.max}', style: AppType.number.copyWith(fontSize: 20, color: t.textSecondary)),
                  ]),
                ),
            ]),
    );
  }
}

/// One permission: what it is for in plain words, before the system asks.
class _Access extends StatelessWidget {
  const _Access({super.key, required this.title, required this.text, required this.granted, required this.refused, required this.onTap, this.busy = false});
  final String title, text, refused;
  final bool? granted;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.outline))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: AppType.titleL.copyWith(color: t.text))),
          Swap(
            id: '$granted',
            alignment: Alignment.centerRight,
            child: granted == null
                ? SButton(label: 'Allow', compact: true, expand: false, busy: busy, variant: SButtonVariant.secondary, onPressed: onTap)
                : SizedBox(
                    height: 44,
                    child: Icon(granted! ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded, size: 28, color: granted! ? t.text : t.textSecondary, semanticLabel: granted! ? 'Allowed' : 'Off'),
                  ),
          ),
        ]),
        const SizedBox(height: 6),
        Text(granted == false ? refused : text, style: AppType.body.copyWith(height: 1.4, color: t.textSecondary)),
      ]),
    );
  }
}
