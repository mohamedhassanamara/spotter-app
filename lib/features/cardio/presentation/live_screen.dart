import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation, MethodChannel, MissingPluginException, PlatformException, SystemChrome;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/platform/platform_words.dart';
import '../../../core/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../../watch/data/watch_sync.dart' show watchStatusProvider;
import '../data/cardio_live.dart';
import '../domain/cardio_run.dart';
import '../domain/session_text.dart';
import 'run_widgets.dart';

Future<void> _screen(String what, bool on) async {
  try {
    await const MethodChannel('spotter/screen').invokeMethod<void>(what, on);
  } on MissingPluginException {
    // Tests.
  } on PlatformException {
    // The screen dims as usual, or stays upright, then.
  }
}

/// Keeps the phone's screen on while a session is being followed on it.
Future<void> keepScreenOn(bool on) => _screen('keepOn', on);

/// Turns the app on its side, or upright again. Asked for with a button and not by how the phone is held, so it works with the phone's own
/// rotation lock on, and a phone that leans on a treadmill stays as it is. The rest of the app is always upright.
Future<void> turnScreen(bool landscape) async {
  if (landscape) await _screen('landscape', true);
  await SystemChrome.setPreferredOrientations(landscape ? const [DeviceOrientation.landscapeRight, DeviceOrientation.landscapeLeft] : const [DeviceOrientation.portraitUp]);
  if (!landscape) await _screen('landscape', false);
}

/// The session being watched in landscape: leaving the screen and coming back keeps it, the next session starts upright.
class _Sideways extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? runId) => state = runId;
}

final _sidewaysProvider = NotifierProvider<_Sideways, String?>(_Sideways.new);

/// The running session: what to do now, for how long, how fast the heart should go and how fast it goes. The same second as on the watch;
/// everything done here happens there too, and the other way round.
class CardioLiveScreen extends ConsumerStatefulWidget {
  const CardioLiveScreen({super.key});

  @override
  ConsumerState<CardioLiveScreen> createState() => _CardioLiveScreenState();
}

class _CardioLiveScreenState extends ConsumerState<CardioLiveScreen> {
  CardioLive? _live;
  bool _leaving = false, _landscape = false;
  int? _step, _tick;

  @override
  void initState() {
    super.initState();
    keepScreenOn(true);
    final run = ref.read(cardioLiveProvider).value?.run.id;
    if (run != null && ref.read(_sidewaysProvider) == run) {
      _landscape = true;
      turnScreen(true);
    }
  }

  @override
  void dispose() {
    keepScreenOn(false);
    if (_landscape) turnScreen(false);
    super.dispose();
  }

  void _turn(String runId, bool landscape) {
    ref.read(_sidewaysProvider.notifier).set(landscape ? runId : null);
    _landscape = landscape;
    turnScreen(landscape);
  }

  /// Upright again before the next screen shows.
  void _upright() {
    if (!_landscape) return;
    _landscape = false;
    turnScreen(false);
  }

  void _back() {
    _upright();
    context.canPop() ? context.pop() : context.go(Routes.cardio);
  }

  /// It ended, here or on the watch: on to the result, or back when nothing was kept.
  Future<void> _ended(String runId) async {
    if (_leaving) return;
    _leaving = true;
    _upright();
    final id = await ref.read(cardioRunnerProvider).finish(runId);
    if (!mounted) return;
    id == null ? _back() : context.pushReplacement(Routes.cardioResult(id));
  }

  Future<void> _end(CardioRun run) async {
    final runner = ref.read(cardioRunnerProvider), now = ref.read(clockProvider)();
    final short = run.activeSeconds(now) < CardioRunner.minSeconds;
    final choice = await showAppSheet<String>(
      context: context,
      builder: (ctx) => AppSheet(
        title: short ? 'Stop already?' : 'End this session?',
        subtitle: short ? 'Under a minute is not saved.' : '${clockText(run.activeSeconds(now))} done${run.at(now).isOver ? '' : ' of ${clockText(run.totalSeconds)}'}.',
        children: [
          if (!short) ...[
            SButton(key: const ValueKey('live-finish'), label: 'Finish and save', icon: Icons.check_rounded, onPressed: () => Navigator.pop(ctx, 'finish')),
            const SizedBox(height: 10),
          ],
          SButton(key: const ValueKey('live-continue'), label: 'Keep going', variant: SButtonVariant.secondary, onPressed: () => Navigator.pop(ctx)),
          const SizedBox(height: 10),
          SButton(key: const ValueKey('live-discard'), label: 'Throw it away', variant: SButtonVariant.destructive, onPressed: () => Navigator.pop(ctx, 'discard')),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'finish') await _ended(run.id);
    if (choice == 'discard') {
      _leaving = true;
      await runner.discard(run.id);
      if (mounted) _back();
    }
  }

  /// The phone buzzes for a new step when no watch does.
  void _feel(RunPosition p, bool watch, bool paused) {
    if (_step != null && _step != p.index + (p.isOver ? 1 : 0) && !watch) p.isOver ? Haptics.celebrate() : Haptics.success();
    _step = p.index + (p.isOver ? 1 : 0);
    if (!paused && !watch && !p.isOver && p.secondsLeft <= 3 && _tick != p.secondsLeft) Haptics.tap();
    _tick = p.secondsLeft;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cardioLiveProvider);
    ref.listen(cardioLiveProvider, (before, now) {
      final was = before?.value ?? _live;
      if (now.hasValue && now.value == null && was != null) _ended(was.run.id);
    });
    if (state.value != null) _live = state.value;
    final live = _live;
    if (live == null) {
      return Scaffold(appBar: AppBar(), body: state.isLoading ? null : Center(child: SButton(label: 'Back to Cardio', expand: false, onPressed: () => context.go(Routes.cardio))));
    }
    final beat = ref.watch(cardioBeatProvider), mine = beat?.runId == live.run.id ? beat : null;
    return Scaffold(
      // Everything has to be on one screen while running. What matters is large already, so very large text grows only a little more.
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: SafeArea(child: RunClock(run: live.run, builder: (context, now) {
          final p = live.run.at(now);
          _feel(p, mine != null, live.run.isPaused);
          return _page(context, live.run, now, p, mine);
        })),
      ),
    );
  }

  Widget _page(BuildContext context, CardioRun run, DateTime now, RunPosition p, CardioBeat? beat) {
    final screen = MediaQuery.sizeOf(context), wide = screen.width > screen.height;
    final top = _top(context, run, now, beat, wide, phone: screen.shortestSide < 600);
    final heart = SCard(key: const ValueKey('live-heart'), child: _heart(context, p.step, beat, p.isOver, run.isPaused));
    if (!wide) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: Column(children: [
          top,
          Expanded(child: _clock(context, run, p, 300)),
          const SizedBox(height: 12),
          heart,
          const SizedBox(height: 12),
          SessionShape(steps: run.steps, position: run.planSeconds(now), height: screen.height < 700 ? 48 : 78),
          const SizedBox(height: 10),
          _next(context, run, now, p),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: _controls(context, run, p)),
        ]),
      );
    }
    // On its side: the clock as large as the height allows, to be read from a treadmill; what to do in the middle; the buttons under the thumb.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(children: [
        top,
        Expanded(
          child: Row(children: [
            Expanded(flex: 9, child: _clock(context, run, p, 420)),
            const SizedBox(width: 20),
            Expanded(
              flex: 10,
              child: Center(
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    heart,
                    const SizedBox(height: 12),
                    SessionShape(steps: run.steps, position: run.planSeconds(now), height: 70),
                    const SizedBox(height: 8),
                    _next(context, run, now, p),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final (i, c) in _controls(context, run, p).indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 10), child: c),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _top(BuildContext context, CardioRun run, DateTime now, CardioBeat? beat, bool wide, {required bool phone}) {
    final t = context.tokens;
    return Row(children: [
      SIconButton(key: const ValueKey('live-back'), icon: Icons.keyboard_arrow_down_rounded, label: 'Back, the session goes on', onPressed: _back),
      Expanded(
        child: Column(children: [
          Text(run.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.watch_rounded, key: ValueKey(beat == null ? 'live-watch-off' : 'live-watch-on'), size: 16, color: beat == null ? t.textTertiary : AppColors.primary, semanticLabel: beat == null ? 'No watch is recording' : 'Your watch is recording'),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '${clockText(run.activeSeconds(now))} · ${activityLabel(run.activity, indoor: run.indoor)}',
                key: const ValueKey('live-elapsed'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.caption.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular),
              ),
            ),
          ]),
        ]),
      ),
      // A tablet turns by itself.
      phone
          ? SIconButton(
              key: const ValueKey('live-turn'),
              icon: Icons.screen_rotation_rounded,
              label: wide ? 'Portrait' : 'Landscape',
              onPressed: () => _turn(run.id, !wide),
            )
          : const SizedBox(width: 44),
    ]);
  }

  /// The part, its countdown, and the ring that empties with it.
  Widget _clock(BuildContext context, CardioRun run, RunPosition p, double largest) {
    final round = p.isOver ? null : run.roundAt(p.index);
    final t = context.tokens, color = run.isPaused ? t.textTertiary : p.isOver ? AppColors.primary : AppColors.zone(p.step.zone);
    return Center(
      child: LayoutBuilder(builder: (context, box) {
        final size = box.biggest.shortestSide.clamp(140.0, largest);
        return SRing(
          value: p.isOver ? 1 : p.secondsLeft / p.step.seconds,
          size: size,
          stroke: 14,
          color: color,
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
              Swap(
                id: run.isPaused ? 'paused' : p.isOver ? 'over' : p.index,
                alignment: Alignment.center,
                sized: false,
                child: FittedBox(child: Text(run.isPaused ? 'Paused' : p.isOver ? 'Plan done' : p.step.name, key: const ValueKey('live-step'), style: AppType.titleL.copyWith(fontSize: 28, color: AppColors.ink(color, on: AppColors.background)))),
              ),
              FittedBox(
                child: Text(
                  p.isOver ? '+${clockText(p.over!)}' : clockText(p.secondsLeft),
                  key: const ValueKey('live-countdown'),
                  style: AppType.displayXL.copyWith(fontSize: size > 300 ? 84 : 74),
                ),
              ),
              FittedBox(child: Text(p.isOver ? 'Finish, or keep going' : round != null ? 'Round ${round.round} of ${round.of}' : 'Part ${p.index + 1} of ${run.steps.length}', key: const ValueKey('live-part'), style: AppType.bodyS.copyWith(color: t.textSecondary))),
            ])),
          ),
        );
      }),
    );
  }

  Widget _next(BuildContext context, CardioRun run, DateTime now, RunPosition p) => Row(children: [
        if (!p.isOver && p.next != null) ...[
          Container(width: 10, height: 10, decoration: BoxDecoration(color: AppColors.zone(p.next!.zone), shape: BoxShape.circle)),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            p.isOver ? 'Everything done' : p.next == null ? 'Last part' : 'Next: ${p.next!.name}, ${shortTime(p.next!.seconds)}',
            key: const ValueKey('live-next'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        Text(p.isOver ? '' : '${clockText(run.totalSeconds - run.planSeconds(now))} left', style: AppType.bodyS.copyWith(color: context.tokens.textSecondary, fontFeatures: AppType.tabular)),
      ]);

  List<Widget> _controls(BuildContext context, CardioRun run, RunPosition p) {
    final runner = ref.read(cardioRunnerProvider);
    return [
      _Round(key: const ValueKey('live-end'), icon: Icons.stop_rounded, label: 'End', color: AppColors.danger, onTap: () => _end(run)),
      if (p.isOver)
        _Round(key: const ValueKey('live-done'), icon: Icons.check_rounded, label: 'Finish', color: AppColors.primary, solid: true, size: 84, onTap: () => _ended(run.id))
      else
        _Round(
          key: const ValueKey('live-pause'),
          icon: run.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
          label: run.isPaused ? 'Resume' : 'Pause',
          color: AppColors.primary,
          solid: true,
          size: 84,
          onTap: () => run.isPaused ? runner.resume(run.id) : runner.pause(run.id),
        ),
      _Round(key: const ValueKey('live-skip'), icon: Icons.skip_next_rounded, label: 'Skip part', color: context.tokens.text, onTap: p.isOver ? null : () => runner.skip(run.id)),
    ];
  }

  Widget _heart(BuildContext context, RunStep step, CardioBeat? beat, bool over, bool paused) {
    final t = context.tokens, bpm = beat?.bpm, pace = over || paused ? RunPace.none : paceOf(step, bpm);
    final (word, color) = switch (pace) {
      RunPace.low => ('Pick it up', AppColors.cool),
      RunPace.high => (step.zone >= 3 ? 'A little easier' : 'Ease off', AppColors.danger),
      // Nobody has to be in the range while warming up or walking.
      RunPace.right when bpm! < step.low! => ('No rush', t.textSecondary),
      RunPace.right => ('Right there', AppColors.primary),
      RunPace.none => (step.byEffort && !over ? 'All out. Go by feel.' : _capital(effortCue(over ? 2 : step.zone)), t.textSecondary),
    };
    final paired = ref.watch(watchStatusProvider.select((s) => s.installed));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Icon(Icons.favorite_rounded, color: bpm == null ? t.textTertiary : AppColors.danger, size: 22),
        const SizedBox(width: 8),
        Text(bpm == null ? '--' : '$bpm', key: const ValueKey('live-bpm'), style: AppType.displayL),
        const SizedBox(width: 6),
        Text('bpm', style: AppType.bodyS.copyWith(color: t.textSecondary)),
        const SizedBox(width: 12),
        Expanded(
          child: Align(alignment: Alignment.centerRight, child: Swap(id: word, sized: false, alignment: Alignment.centerRight, child: Text(word, key: const ValueKey('live-pace'), textAlign: TextAlign.right, style: AppType.title.copyWith(color: AppColors.ink(color))))),
        ),
      ]),
      if (!step.byEffort && !over) ...[
        const SizedBox(height: 6),
        RangeGauge(step: step, bpm: bpm),
        const SizedBox(height: 2),
        Text('Aim for ${step.low}–${step.high} bpm · ${zoneWord(step.zone).toLowerCase()}', key: const ValueKey('live-range'), style: AppType.bodyS.copyWith(color: t.textSecondary)),
      ],
      if (beat == null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            paired ? 'Open Spotter on your ${PlatformWords.watch} to see your heart rate here.' : 'No watch: go by how it feels.',
            key: const ValueKey('live-no-watch'),
            style: AppType.caption.copyWith(color: t.textSecondary),
          ),
        ),
    ]);
  }

  static String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _Round extends StatelessWidget {
  const _Round({super.key, required this.icon, required this.label, required this.color, required this.onTap, this.solid = false, this.size = 62});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool solid;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        duration: motion(context, Motion.fast),
        opacity: onTap == null ? 0.35 : 1,
        child: Pressable(
          onTap: onTap,
          haptic: true,
          semanticLabel: label,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(shape: BoxShape.circle, color: solid ? color : context.tokens.raised),
              child: Icon(icon, size: size * 0.52, color: solid ? context.tokens.onMint : color),
            ),
            const SizedBox(height: 6),
            SizedBox(width: 84, child: Text(label, textAlign: TextAlign.center, style: AppType.caption.copyWith(color: context.tokens.textSecondary, fontWeight: FontWeight.w600))),
          ]),
        ),
      );
}
