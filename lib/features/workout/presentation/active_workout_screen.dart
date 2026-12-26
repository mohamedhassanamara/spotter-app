import '../../../core/sounds.dart';
import '../../../core/domain/units.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/diagnostics/error_log.dart';
import '../../../core/domain/equipment.dart';
import '../../../core/domain/training.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../coach/data/coach_context.dart' show loadTypeOf;
import '../../coach/domain/guardrail.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/domain/load_kinds.dart';
import '../../program/data/program_repository.dart';
import '../../settings/presentation/gym_equipment_card.dart' show editLoad;
import '../../tutorials/presentation/form_check_sheet.dart';
import '../../recovery/domain/recovery.dart';
import '../../recovery/presentation/recovery_card.dart' show muscleNames;
import '../data/routine_sync.dart';
import '../data/session_repository.dart';
import '../domain/drop_suggestions.dart' show failureAllowed;
import '../domain/set_kinds.dart';
import '../domain/superset_rounds.dart';
import 'exercise_block.dart';
import 'exercise_navigator.dart';
import 'keypad.dart';
import 'logger_dock.dart';
import 'step_picker.dart';
import '../../../core/domain/weight_step.dart';
import '../../coach/domain/praise.dart';
import '../data/history_repository.dart' show loggedSetFromRow;
import '../domain/rest_preview.dart';
import '../domain/rest_rules.dart';
import 'rest_flight.dart';
import 'rest_timer.dart';
import 'replace_sheet.dart';
import 'superset_style.dart';
import '../../companion/application/companion_controller.dart';
import '../../companion/application/workout_spotter.dart';
import '../../companion/presentation/spotter_strip.dart';
import '../../companion/rig/mascot_pose.dart';

/// The active workout, Liftoff-style: compact set rows, a custom keypad for KG/REPS, rest shown in the
/// header (never full screen), and a minimize button that leaves a mini bar over the tabs.
class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({super.key});

  @override
  ConsumerState<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends ConsumerState<ActiveWorkoutScreen> with WidgetsBindingObserver, TickerProviderStateMixin {
  /// Being saved: the workout stays on screen as it was, without taking input, until the results replace it.
  bool _finishing = false;

  /// Saving takes long enough to be noticed: only then the Finish button shows it is busy (a loader that flashes is worse than none).
  bool _savingSlowly = false;
  Timer? _patience;
  bool _headsUpDismissed = false;

  bool _hideWarmups = false;
  KeypadTarget? _target;
  KeypadBuffer? _buffer;
  final Set<KeypadTarget> _edited = {};
  final Map<KeypadTarget, GlobalKey> _cellKeys = {};
  final Map<int, GlobalKey> _exerciseKeys = {};
  final _notes = TextEditingController();
  final _notesFocus = FocusNode();
  bool _notesLoaded = false;

  GlobalKey _keyFor(KeypadTarget t) => _cellKeys.putIfAbsent(t, GlobalKey.new);

  /// The check circles, and the rest ring in the header the one just ticked flies to.
  final Map<int, GlobalKey> _checkKeys = {};
  final _restRing = GlobalKey();

  final _scroll = ScrollController();
  final _keypadKey = GlobalKey();

  /// The exercises on screen, with the ones just added or removed still opening or closing.
  late final PresenceList<ActiveExercise> _exercises = PresenceList(
    vsync: this,
    duration: Motion.medium,
    idOf: (e) => e.row.id,
    onGone: () {
      if (mounted) setState(() {});
    },
  );

  /// What was typed and saved, until the session read back from the database includes it (see [BlockContext.written]).
  final Map<KeypadTarget, double> _written = {};
  ActiveSession? _writtenOn;

  /// The workout is over and this screen is on its way out: it keeps showing what it showed.
  bool _leaving = false;
  ActiveSession? _last;

  /// Scrolls the focused cell into view once the keypad has finished rising.
  Timer? _reveal;

  /// Spotter, the coach mascot: reacts to the workout (never waits on it).
  late final _spotter = WorkoutSpotter(ref);
  int? _spotterExercise;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notesFocus.addListener(() {
      if (!_notesFocus.hasFocus) _saveNotes();
      setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reveal?.cancel();
    _patience?.cancel();
    _notes.dispose();
    _notesFocus.dispose();
    _scroll.dispose();
    _exercises.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep the gym equipment and history live: the keypad's ±, drop sets and the form-reset offer read
    // the derived grid with `ref.read`, which a provider nobody watches would leave paused on defaults.
    ref.watch(gymEquipmentProvider);
    ref.watch(historyProvider);
    final active = ref.watch(activeSessionProvider);
    final catalog = ref.watch(catalogProvider).value ?? const <String, ExerciseInfo>{};
    final (String id, Widget page) = active.when(
        skipLoadingOnReload: true,
        loading: () => ('loading', Scaffold(appBar: AppBar(), body: const SkeletonList(items: 3, itemHeight: 220))),
        error: (e, _) => ('error', Scaffold(appBar: AppBar(), body: Center(child: Text('$e')))),
        data: (now) {
          final session = _finishing ? _last : now ?? (_leaving ? _last : null);
          if (session == null) {
            return (
              'none',
              Scaffold(
                appBar: AppBar(title: const Text('Workout')),
                body: EmptyState(
                  icon: Icons.fitness_center,
                  title: 'No workout in progress',
                  message: 'Start one from Home or the Train tab.',
                  action: FilledButton(onPressed: () => context.go(Routes.train), child: const Text('Go to Train')),
                ),
              ),
            );
          }
          _last = session;
          if (!_notesLoaded) {
            _notes.text = session.session.notes;
            _notesLoaded = true;
          }
          return ('active', _buildActive(context, session, catalog));
        },
      );
    return PopScope(
      canPop: !_finishing,
      child: AbsorbPointer(absorbing: _finishing, child: Swap(id: id, fill: true, duration: Motion.medium, child: page)),
    );
  }

  // ---------------------------------------------------------------------------
  // Layout
  // ---------------------------------------------------------------------------

  Widget _buildActive(BuildContext context, ActiveSession session, Map<String, ExerciseInfo> catalog) {
    final target = _target;
    ActiveExercise? targetEx;
    if (target != null) {
      targetEx = session.exercises.where((e) => e.sets.any((s) => s.id == target.setId)).firstOrNull;
      if (targetEx == null) {
        // The set disappeared (deleted / exercise removed): close the keypad.
        WidgetsBinding.instance.addPostFrameCallback((_) => _closeKeypad(commit: false));
      }
    }
    final labels = supersetLabels(session.exercises, id: (e) => e.row.id, group: (e) => e.row.supersetGroup);
    final t = context.tokens;

    // Which exercise and which set the person is on: the one being typed into, else the first with sets left.
    final current = _currentIndex(session, targetEx ?? _following(session)?.exercise);
    final settings = ref.watch(currentSettingsProvider);
    final now = ref.watch(clockProvider)();
    final resting = settings.restEndsAt != null && settings.restEndsAt!.isAfter(now);
    // Doing now: what follows the last set logged, wherever that was; before the first one, the first set of the workout.
    final following = _following(session);
    final doing = target != null ? null : following ?? (current < 0 ? null : _open(session.exercises[current]));
    final activeSetId = target?.setId ?? doing?.set.id;
    final upNextSetId = resting ? _upNext(session) : null;
    final bottomInset = target == null ? MediaQuery.viewPaddingOf(context).bottom : 0.0;
    // Fable idea "The workout's thread": every working set of the session on one thin line under the header.
    final allSets = [for (final e in session.exercises) ...e.sets.where((s) => !s.isWarmup)];
    final setsDone = allSets.where((s) => s.completed).length;
    final allDone = allSets.isNotEmpty && setsDone == allSets.length;
    _syncSpotter(session, catalog, current, resting: resting, allDone: allDone);

    final instant = reduceMotion(context) || !TickerMode.valuesOf(context).enabled;
    final shown = [for (final p in _exercises.sync(session.exercises, instant: instant)) (item: p.item, animation: p.animation, leaving: p.leaving)];
    final order = [for (final e in session.exercises) e.row.id].join(',');
    double? written(KeypadTarget t) => identical(session, _writtenOn) ? _written[t] : null;

    return Scaffold(
      appBar: AppBar(
        // The exercise strip sits between this bar and the list: the bar casts no scrolled-under shadow on it.
        notificationPredicate: (_) => false,
        leading: SIconButton(
          icon: Icons.keyboard_arrow_down_rounded,
          label: 'Minimize workout',
          filled: false,
          size: 44,
          onPressed: _minimize,
        ),
        titleSpacing: 0,
        title: Row(children: [
          Flexible(
            child: InkWell(
              onTap: () => _rename(session),
              child: Swap(id: session.session.name, alignment: Alignment.centerLeft, child: Text(session.session.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 18))),
            ),
          ),
          const SizedBox(width: 10),
          WorkoutClock(startedAt: session.session.startedAt, showRest: target != null),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            // Every set done: the button breathes, ready to be pressed.
            child: _ReadyGlow(
              ready: allDone,
              child: SButton(
                label: 'Finish',
                variant: SButtonVariant.secondary,
                compact: true,
                expand: false,
                busy: _savingSlowly,
                onPressed: () => _finish(session, catalog),
              ),
            ),
          ),
        ],
      ),
      body: Column(children: [
        Reveal(
          child: allSets.isEmpty
              ? null
              : Padding(
                  key: const ValueKey('workout-thread'),
                  padding: EdgeInsets.symmetric(horizontal: t.screenMargin),
                  child: SProgressBar(value: setsDone / allSets.length, height: 3, track: t.raised, semanticLabel: 'Workout progress, $setsDone of ${allSets.length} sets'),
                ),
        ),
        SpotterStrip(
          height: ExerciseNavigator.height,
          resting: resting,
          restEndsAt: settings.restEndsAt,
          restTotal: settings.restTotalSeconds,
          muted: ref.watch(currentCompanionSettingsProvider).mutedFor(session.session.id),
          onRestPhase: (phase, total) => _spotterRest(phase, total, catalog),
          child: session.exercises.length > 1
              ? ExerciseNavigator(
                  exercises: session.exercises,
                  catalog: catalog,
                  currentIndex: current < 0 ? 0 : current,
                  onTap: (i) => _jumpTo(session.exercises[i].row.id),
                )
              : null,
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusScope.of(context).unfocus(),
            child: CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 0),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _FatigueHeadsUp(
                        show: session.session.routineId != null && !_headsUpDismissed,
                        session: session,
                        catalog: catalog,
                        onDismiss: () => setState(() => _headsUpDismissed = true),
                      ),
                    ]),
                  ),
                ),
                for (final (:item, :animation, :leaving) in shown) ...[
                  // A zero-height anchor above each exercise: the navigator scrolls to it.
                  SliverToBoxAdapter(child: SizedBox(key: _exerciseKeys.putIfAbsent(item.row.id, GlobalKey.new), height: 0)),
                  SliverIgnorePointer(
                    key: ValueKey('exercise-sliver-${item.row.id}'),
                    ignoring: leaving,
                    sliver: SliverMoveToPlace(
                      order: order,
                      sliver: ExerciseBlock(
                    key: ValueKey('exercise-${item.row.id}'),
                    exercise: item,
                    presence: animation,
                    info: catalog[item.row.exerciseId],
                    ctx: BlockContext(
                      focused: _target,
                      buffer: _buffer,
                      edited: _edited,
                      cellKey: _keyFor,
                      onFocus: (t) => _focus(t),
                      onComplete: (s) => _complete(session, item, s),
                      onCommit: () => _closeKeypad(),
                      onTapOutside: _tapOutsideKeypad,
                      onCopyPrev: _copyPrev,
                      hideWarmups: _hideWarmups,
                      onToggleWarmups: () => setState(() => _hideWarmups = !_hideWarmups),
                      supersetLabel: labels[item.row.id]?.label,
                      supersetRestNote: _supersetRestNote(session, item, labels),
                      supersetColor: labels[item.row.id]?.color,
                      onMenu: (a) => _exerciseMenu(session, item, catalog, a),
                      activeSetId: activeSetId,
                      upNextSetId: upNextSetId,
                      checkKey: (id) => _checkKeys.putIfAbsent(id, GlobalKey.new),
                      written: written,
                    ),
                  ),
                    ),
                  ),
                ],
                SliverPadding(
                  // Clear of the home indicator at the end of the list (the keypad's own SafeArea covers it while open).
                  padding: EdgeInsets.fromLTRB(t.screenMargin, 0, t.screenMargin, 32 + (allSets.isEmpty ? bottomInset : 0)),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Reveal(
                        child: session.exercises.isNotEmpty
                            ? null
                            : Padding(
                                padding: const EdgeInsets.symmetric(vertical: 24),
                                child: Text('Empty workout. Add your first exercise.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                              ),
                      ),
                      OutlinedButton.icon(onPressed: () => _addExercise(session), icon: const Icon(Icons.add_rounded), label: const Text('Add exercise')),
                      const SizedBox(height: 12),
                      _notesField(),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                        onPressed: () => _discard(session),
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: const Text('Discard workout'),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
        Reveal(
          fade: false,
          child: target != null || allSets.isEmpty
              ? null
              : LoggerDock(
                  exercise: doing?.exercise,
                  name: doing == null ? '' : doing.exercise.row.displayName ?? catalog[doing.exercise.row.exerciseId]?.name ?? doing.exercise.row.exerciseId,
                  set: doing?.set,
                  prev: doing == null ? null : _prevOf(doing.exercise, doing.set),
                  plate: doing == null ? null : platePlansOf(doing.exercise, catalog[doing.exercise.row.exerciseId], ref.watch(gymEquipmentProvider).value)[doing.set.id],
                  endsAt: resting ? settings.restEndsAt : null,
                  restTotal: settings.restTotalSeconds,
                  allDone: allDone,
                  ringKey: _restRing,
                  onLog: (s) => _logFromDock(session, doing!.exercise, s),
                  onEdit: _focus,
                  onCopyPrev: _copyPrev,
                  onFinish: () => _finish(session, catalog),
                  finishing: _savingSlowly,
                ),
        ),
        // The keypad rises from the bottom edge and sinks back; a tap in between turns it around where it is.
        Reveal(
          duration: Motion.medium,
          fade: false,
          child: target == null || targetEx == null || _buffer == null
              ? null
              : WorkoutKeypad(
            key: _keypadKey,
            field: target.field,
            increment: ref.watch(exerciseStepProvider(targetEx.row.exerciseId)),
            unit: ref.watch(weightUnitProvider),
            onStepLongPress: () => _pickStep(targetEx!),
            signToggle: isAssisted(targetEx.row.exerciseId),
            // (`?.`: a key of the keypad that is on its way out must do nothing.)
            onDigit: (d) => setState(() => _buffer?.digit(d)),
            onDot: () => setState(() => _buffer?.dot()),
            onBackspace: () => setState(() => _buffer?.backspace()),
            onStep: (dir) => setState(() => _buffer?.step(dir,
                increment: Units.shown(ref.read(exerciseStepProvider(targetEx!.row.exerciseId))),
                fallback: target.field == KeypadField.kg ? Units.shown(_cellValue(session, target)) : _cellValue(session, target),
                maxLoad: switch (ref.read(exerciseGridProvider(targetEx.row.exerciseId))?.maxLoad) { final m? => Units.shown(m), _ => null },
                allowNegative: isAssisted(targetEx.row.exerciseId))),
            onCopy: () => _copy(session, targetEx!),
            onSign: () => setState(() => _buffer?.toggleSign()),
            onNext: () => _next(session),
            onHide: () => _closeKeypad(),
          ),
        ),
      ]),
    );
  }

  /// Spotter follows the workout: greets it once, announces each exercise before its first set, and watches or rests.
  void _syncSpotter(ActiveSession session, Map<String, ExerciseInfo> catalog, int current, {required bool resting, required bool allDone}) {
    if (_finishing) return;
    final ex = current < 0 ? null : session.exercises[current];
    final changed = ex != null && ex.row.id != _spotterExercise;
    if (changed) _spotterExercise = ex.row.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = ref.read(companionProvider.notifier);
      c.setAmbient(allDone ? MascotState.idle : (resting ? MascotState.resting : MascotState.watching));
      _spotter.workoutShown(session, catalog);
      if (changed && !resting) _spotter.exerciseUp(session, ex, catalog);
    });
  }

  void _spotterRest(RestPhase phase, int total, Map<String, ExerciseInfo> catalog) {
    if (_finishing) return;
    final session = ref.read(activeSessionProvider).value;
    if (session == null) return;
    WorkoutSet? last;
    ActiveExercise? lastEx;
    for (final e in session.exercises) {
      for (final s in e.sets) {
        if (s.completed && s.completedAt != null && (last == null || s.completedAt!.isAfter(last.completedAt!))) {
          last = s;
          lastEx = e;
        }
      }
    }
    final next = last == null || lastEx == null ? null : nextSetAfter(session, lastEx, last);
    final name = next == null ? null : (next.exercise.row.displayName ?? catalog[next.exercise.row.exerciseId]?.name ?? next.exercise.row.exerciseId);
    _spotter.rest(phase, session, catalog, seconds: total, next: name == null ? null : '$name, ${loadReps(next!.set)}', nextSetId: next?.set.id);
    // The rest is over: a new exercise gets its own intro.
    if (phase == RestPhase.ending && next != null && next.exercise.row.id != lastEx?.row.id) _spotterExercise = null;
  }

  /// The exercise the person is on: the one being typed into, else the first with a working set left, else the last. -1 when empty.
  int _currentIndex(ActiveSession session, ActiveExercise? typing) {
    if (session.exercises.isEmpty) return -1;
    if (typing != null) return session.exercises.indexWhere((e) => e.row.id == typing.row.id);
    final i = session.exercises.indexWhere((e) => !exerciseDone(e));
    return i >= 0 ? i : session.exercises.length - 1;
  }

  /// The set to do now: the first one left after the last one ticked (skipped warm-ups do not hold the highlight back), else the first one left.
  int? _activeSet(ActiveExercise e) {
    final lastDone = e.sets.lastIndexWhere((s) => s.completed);
    final after = e.sets.skip(lastDone + 1).where((s) => !s.completed).firstOrNull;
    return (after ?? e.sets.where((s) => !s.completed).firstOrNull)?.id;
  }

  ({ActiveExercise exercise, WorkoutSet set})? _open(ActiveExercise e) {
    final id = _activeSet(e);
    return id == null ? null : (exercise: e, set: e.sets.firstWhere((s) => s.id == id));
  }

  /// The set after the one logged last. Warm-ups that were passed over do not come back.
  ({ActiveExercise exercise, WorkoutSet set})? _following(ActiveSession session) {
    final id = _upNext(session);
    if (id == null) return null;
    final e = session.exercises.firstWhere((e) => e.sets.any((s) => s.id == id));
    final s = e.sets.firstWhere((s) => s.id == id);
    return s.isWarmup && e.sets.any((x) => !x.isWarmup && x.completed) ? null : (exercise: e, set: s);
  }

  /// While resting: the set that comes after the one ticked last.
  int? _upNext(ActiveSession session) {
    WorkoutSet? last;
    ActiveExercise? lastEx;
    for (final e in session.exercises) {
      for (final s in e.sets) {
        if (s.completed && s.completedAt != null && (last == null || s.completedAt!.isAfter(last.completedAt!))) {
          last = s;
          lastEx = e;
        }
      }
    }
    if (last == null || lastEx == null) return null;
    return nextSetAfter(session, lastEx, last)?.set.id;
  }

  /// The dock logs without anyone touching the list: when the next set is in another exercise, the list goes there.
  Future<void> _logFromDock(ActiveSession session, ActiveExercise ex, WorkoutSet s) async {
    await _complete(session, ex, s);
    final now = await ref.read(sessionRepositoryProvider).loadActive();
    if (now == null || !mounted) return;
    final next = _following(now)?.exercise.row.id;
    if (next != null && next != ex.row.id) await _jumpTo(next);
  }

  /// Navigator tap: the typed value is saved, then the list scrolls so that exercise's header is at the top.
  Future<void> _jumpTo(int sessionExerciseId) async {
    final duration = motion(context, Motion.slow);
    await _closeKeypad();
    final c = _exerciseKeys[sessionExerciseId]?.currentContext;
    if (!mounted || c == null || !c.mounted) return;
    await Scrollable.ensureVisible(c, alignment: 0, duration: duration, curve: Motion.enter);
  }

  Widget _notesField() {
    final open = _notesFocus.hasFocus;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // Focused, a long note opens to four lines.
      child: SmoothSize(
        child: TextField(
        key: const ValueKey('workout-notes'),
        controller: _notes,
        focusNode: _notesFocus,
        minLines: 1,
        maxLines: open ? 4 : 1,
        textCapitalization: TextCapitalization.sentences,
        onTap: () => _closeKeypad(),
        style: AppType.bodyS,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          prefixIcon: Icon(Icons.sticky_note_2_outlined, size: 18),
          prefixIconConstraints: BoxConstraints(minWidth: 40, minHeight: 36),
          hintText: 'Note for this workout',
        ),
      ),
      ),
    );
  }

  Future<void> _saveNotes() async {
    final session = ref.read(activeSessionProvider).value;
    if (session == null || _notes.text == session.session.notes) return;
    await ref.read(sessionRepositoryProvider).setSessionNotes(session.session.id, _notes.text);
  }

  /// "No rest → A2" for the first of a pair, "Rest 1:00 after the round" on the last.
  String? _supersetRestNote(ActiveSession session, ActiveExercise e, Map<int, ({String label, Color color})> labels) {
    final g = e.row.supersetGroup;
    if (g == null || labels[e.row.id] == null) return null;
    final members = session.exercises.where((x) => x.row.supersetGroup == g).toList();
    final i = members.indexWhere((x) => x.row.id == e.row.id);
    if (i < members.length - 1) return 'No rest, on to ${labels[members[i + 1].row.id]?.label ?? 'next'}';
    final longest = members.map((x) => x.row.restSeconds).reduce(math.max);
    return 'Rest ${formatClock(Duration(seconds: longest))} after the round';
  }

  LoggedSet? _prevOf(ActiveExercise ex, WorkoutSet s) {
    final log = ref.read(historyProvider).value?.sessions.reversed.expand((s) => s.exercises).where((e) => e.exerciseId == ex.row.exerciseId).firstOrNull;
    return log == null ? null : PrevSets(log.loggedSets).forSet(s, ex.sets);
  }

  double _increment(ExerciseInfo? info) => ref.read(currentSettingsProvider).increments.of(info?.equipmentKind ?? EquipmentKind.other);

  // ---------------------------------------------------------------------------
  // Keypad
  // ---------------------------------------------------------------------------

  /// Long-press on − / +: the exercise's step. Saved in settings; the keypad labels follow at once.
  Future<void> _pickStep(ActiveExercise ex) async {
    final id = ex.row.exerciseId;
    final info = ref.read(catalogProvider).value?[id];
    final picked = await showStepPicker(
      context,
      exerciseName: info?.name ?? 'this exercise',
      currentKg: ref.read(exerciseStepProvider(id)),
      defaultKg: switch (info == null ? fallbackStep : defaultStepFor(equipment: info.equipment, name: info.name, isCustom: info.isCustom)) { final kg => Units.lb ? poundStepFor(kg) : kg },
      unit: ref.read(weightUnitProvider),
    );
    if (picked == null) return;
    await ref.read(settingsControllerProvider).setExerciseStep(id, picked.reset ? null : picked.stepKg);
  }

  WorkoutSet? _setById(ActiveSession session, int id) =>
      session.exercises.expand((e) => e.sets).where((s) => s.id == id).firstOrNull;

  double _cellValue(ActiveSession session, KeypadTarget t) {
    final s = _setById(session, t.setId);
    if (s == null) return 0;
    return t.field == KeypadField.kg ? s.weight : s.reps.toDouble();
  }

  Future<void> _focus(KeypadTarget t) async {
    _pendingTypedSetId = null;
    // A snackbar would sit on top of the keypad's bottom row.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    FocusScope.of(context).unfocus();
    final rise = motion(context, Motion.medium);
    await _commit();
    final session = ref.read(activeSessionProvider).value;
    final assisted = session?.exercises.any((e) => isAssisted(e.row.exerciseId) && e.sets.any((s) => s.id == t.setId)) ?? false;
    final wasOpen = _target != null;
    setState(() {
      _target = t;
      _buffer = KeypadBuffer(field: t.field, text: assisted && t.field == KeypadField.kg ? '-' : '');
    });
    // Keep the edited cell above the keypad: once the keypad has risen (the list is at its final height only then).
    void reveal() {
      final c = _keyFor(t).currentContext;
      if (mounted && _target == t && c != null && c.mounted) Scrollable.ensureVisible(c, alignment: 0.35, duration: const Duration(milliseconds: 200));
    }

    if (wasOpen || rise == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) => reveal());
    } else {
      // The list scrolls while the keypad rises, as one movement; once it is up, the cell is checked against its real place.
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollWithKeypad(t, rise));
      _reveal?.cancel();
      _reveal = Timer(rise + const Duration(milliseconds: 20), reveal);
    }
  }

  /// Scrolls so the cell ends up a third down the space the open keypad will leave (its full height is known from its first frame).
  void _scrollWithKeypad(KeypadTarget t, Duration rise) {
    final cell = _keyFor(t).currentContext?.findRenderObject(), keypad = _keypadKey.currentContext?.findRenderObject();
    if (!mounted || _target != t || !_scroll.hasClients || cell is! RenderBox || keypad is! RenderBox || !keypad.hasSize) return;
    final viewport = RenderAbstractViewport.maybeOf(cell);
    if (viewport == null) return;
    final p = _scroll.position;
    final left = p.viewportDimension - keypad.size.height;
    final to = viewport.getOffsetToReveal(cell, 0).offset - 0.35 * (left - cell.size.height);
    p.animateTo(to.clamp(p.minScrollExtent, p.maxScrollExtent), duration: rise, curve: Motion.even);
  }

  /// Writes what's typed into the focused cell (nothing when the buffer is empty). Returns the id of
  /// the set that was written, or null when there was nothing typed.
  Future<int?> _commit() async {
    final t = _target, b = _buffer;
    if (t == null || b == null || b.isEmpty) return null;
    final typed = b.value;
    if (typed == null) return null;
    final v = t.field == KeypadField.kg ? Units.stored(typed) : typed;
    final repo = ref.read(sessionRepositoryProvider);
    final before = ref.read(activeSessionProvider).value;
    if (!identical(before, _writtenOn)) _written.clear();
    _writtenOn = before;
    _written[t] = t.field == KeypadField.kg ? v : v.round().clamp(0, 999).toDouble();
    if (t.field == KeypadField.kg) {
      await repo.updateSet(t.setId, weight: v);
      // Pending drop sets under this set follow its new load.
      final session = ref.read(activeSessionProvider).value;
      final ex = session?.exercises.where((e) => e.sets.any((x) => x.id == t.setId)).firstOrNull;
      if (ex != null) {
        await repo.refreshDrops(t.setId,
            increment: _increment(ref.read(catalogProvider).value?[ex.row.exerciseId]), grid: ref.read(exerciseGridProvider(ex.row.exerciseId)));
      }
    } else {
      await repo.updateSet(t.setId, reps: v.round().clamp(0, 999));
    }
    _edited.add(t);
    b.text = '';
    return t.setId;
  }

  /// The app is leaving the foreground (home button, app switcher, lock, a call): save what's typed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _commit();
  }

  /// PREV tap: the previous session's numbers replace the set's, and whatever was typed for it is
  /// discarded (otherwise the stale typed value would overwrite the copy at ✓).
  Future<void> _copyPrev(WorkoutSet s, LoggedSet prev) async {
    if (_target?.setId == s.id) _buffer?.text = '';
    _written.clear();
    await ref.read(sessionRepositoryProvider).updateSet(s.id, weight: prev.weight, reps: prev.reps);
    _edited
      ..add(KeypadTarget(s.id, KeypadField.kg))
      ..add(KeypadTarget(s.id, KeypadField.reps));
    if (mounted) setState(() {});
  }

  /// A set typed into, then the keypad closed by a tap outside the table: Finish still logs it (typing its numbers
  /// means it was done), just as if the keypad had stayed open.
  int? _pendingTypedSetId;

  Future<void> _tapOutsideKeypad() async {
    final id = await _commit();
    if (id != null) _pendingTypedSetId = id;
    await _closeKeypad(commit: false);
  }

  Future<void> _closeKeypad({bool commit = true}) async {
    if (commit) await _commit();
    if (mounted) {
      setState(() {
        _target = null;
        _buffer = null;
      });
    }
  }

  /// NEXT: KG → REPS → the next set's KG (next exercise after the last set), then close.
  Future<void> _next(ActiveSession session) async {
    final t = _target;
    if (t == null) return;
    await _commit();
    if (t.field == KeypadField.kg) return _focus(KeypadTarget(t.setId, KeypadField.reps));
    final all = [
      for (final s in supersetOrder(session.exercises))
        if (!(_hideWarmups && s.isWarmup)) s,
    ];
    final i = all.indexWhere((s) => s.id == t.setId);
    final next = all.skip(i + 1).where((s) => !s.completed).firstOrNull;
    if (next == null) return _closeKeypad(commit: false);
    return _focus(KeypadTarget(next.id, KeypadField.kg));
  }

  /// Copy: PREV for this set, or the set above when there's no PREV.
  Future<void> _copy(ActiveSession session, ActiveExercise ex) async {
    final t = _target;
    if (t == null) return;
    final history = ref.read(historyProvider).value;
    final prevLog = history?.sessions.reversed.expand((s) => s.exercises).where((e) => e.exerciseId == ex.row.exerciseId).firstOrNull;
    final s = _setById(session, t.setId);
    if (s == null) return;
    double? w;
    int? r;
    final prev = prevLog == null ? null : PrevSets(prevLog.loggedSets).forSet(s, ex.sets);
    if (prev != null) {
      w = prev.weight;
      r = prev.reps;
    } else {
      final i = ex.sets.indexWhere((x) => x.id == s.id);
      if (i > 0) {
        w = ex.sets[i - 1].weight;
        r = ex.sets[i - 1].reps;
      }
    }
    if (w == null || r == null) return;
    _written.clear();
    await ref.read(sessionRepositoryProvider).updateSet(s.id, weight: w, reps: r);
    _edited
      ..add(KeypadTarget(s.id, KeypadField.kg))
      ..add(KeypadTarget(s.id, KeypadField.reps));
    setState(() => _buffer?.text = '');
  }

  // ---------------------------------------------------------------------------
  // Sets
  // ---------------------------------------------------------------------------

  /// ✓: logs what's in the row (the suggestion when the cells weren't touched), with the effort shown.
  /// The reason sheet appears only for a set that was too heavy: load above the suggestion and reps
  /// below the bottom of the range (section 7).
  Future<void> _complete(ActiveSession session, ActiveExercise ex, WorkoutSet tapped, {bool quiet = false}) async {
    final repo = ref.read(sessionRepositoryProvider);
    if (_target?.setId == tapped.id) {
      await _closeKeypad();
    } else {
      await _commit();
    }
    // Read the set from the database: the session stream can still hold the numbers from before the
    // commit above, and ✓ would log those instead of what was just typed.
    final s = await repo.workoutSet(tapped.id) ?? tapped;
    if (s.completed) {
      await repo.uncompleteSet(s.id);
      // Its rest timer goes with it (in-app, Live Activity, pending notification).
      final done = session.exercises.expand((e) => e.sets).where((x) => x.completed && x.completedAt != null && x.id != s.id).toList()
        ..sort((a, b) => a.completedAt!.compareTo(b.completedAt!));
      final latest = s.completedAt != null && (done.isEmpty || !done.last.completedAt!.isAfter(s.completedAt!));
      await ref.read(restTimerProvider).cancelIfFor(s.id, latestDone: latest);
      return;
    }
    final rpe = s.isWarmup || s.kind == SetKind.hold ? null : (s.rpe ?? Effort.fromRir(s.targetRir ?? ex.row.targetRir).rpe);
    OverrideReason? reason;
    if (repo.needsReason(s, weight: s.weight, reps: s.reps, exerciseRepMin: ex.row.repMin)) {
      if (!mounted) return;
      reason = await _askReason(s);
      if (reason == null) return;
    }
    // A set logged is a success; the last set of an exercise gets the firmer two-beat pattern.
    final lastOfExercise = !s.isWarmup && ex.sets.every((x) => x.isWarmup || x.completed || x.id == s.id);
    lastOfExercise ? Haptics.exerciseDone() : Haptics.success();
    Sounds.plate();
    await repo.completeSet(
      s,
      weight: s.weight,
      reps: s.reps,
      rpe: rpe,
      isWarmup: s.isWarmup,
      reason: reason,
      now: ref.read(clockProvider)(),
      exerciseRepMin: ex.row.repMin,
      restEndedAt: _skippedRestEnd(ex, s),
    );
    if (quiet) return;
    // Missed reps change the later sets of this exercise (and only those).
    await repo.adaptLaterSets(s,
        grid: ref.read(exerciseGridProvider(ex.row.exerciseId)), exerciseRepMin: ex.row.repMin);
    // A working set below the range gets a suggested drop right under it (or the rest-and-repeat note where failure is unsafe).
    final dropped = await _suggestMissedDrop(ex, s);
    await _maybePraise(session, ex, s.id);
    final logged = await repo.workoutSet(s.id);
    if (logged != null && mounted) unawaited(_spotter.setDone(session, ex, logged, ref.read(catalogProvider).value ?? const {}, dropped: dropped));
    // No rest between a set and its drop (the session read above does not have the new row yet).
    if (dropped) {
      await ref.read(restTimerProvider).stop();
    } else {
      await _startRest(session, ex, s);
      _flyRest(s.id);
    }
    await _maybeOfferFormReset(ex, s);
  }

  /// The rest that [setId] just started grows out of its check circle into the header's clock.
  void _flyRest(int setId) {
    final from = _checkKeys[setId];
    if (!mounted || from == null || !ref.read(restTimerProvider).isFor(setId)) return;
    if (!TickerMode.valuesOf(context).enabled || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    RestFlight.launch(context, from: from, to: _restRing);
  }

  Future<bool> _suggestMissedDrop(ActiveExercise ex, WorkoutSet s) async {
    final info = ref.read(catalogProvider).value?[ex.row.exerciseId];
    final gym = ref.read(gymEquipmentProvider).value;
    final model = info == null || gym == null
        ? null
        : gym.modelFor(info.id, gym.resolveType(info.id, kind: info.equipmentKind, type: loadTypeOf(info), assisted: isAssisted(info.id)));
    // The plates on the machine now: the loadouts the logger built up set by set, up to this one (follow-ups never move them).
    final upTo = [for (final x in ex.sets) if (!x.isFollowUp && x.weight > 0 && x.position <= s.position) x.id == s.id ? s.weight : x.weight];
    final loaded = model == null || !model.plateBased || upTo.isEmpty ? null : model.chain(upTo).last?.to;
    final slots = decodeSlots(ex.row.programSlots);
    final program = slots.isEmpty ? null : await ref.read(programProvider.future);
    final slotOk = program?.slot(slots.first)?.rir0AttemptFailure ?? true;
    final r = await ref.read(sessionRepositoryProvider).suggestMissedDrop(
          s,
          grid: ref.read(exerciseGridProvider(ex.row.exerciseId)),
          model: model,
          loaded: loaded,
          exerciseRepMin: ex.row.repMin,
          failureAllowed: failureAllowed(exerciseName: ex.row.displayName ?? info?.name ?? '', slotAllowsFailure: slotOk),
        );
    if (r.note != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.note!)));
    return r.id != null;
  }

  /// When the rest before [s] was skipped, if it was: the previous done set of the exercise is where that rest started.
  DateTime? _skippedRestEnd(ActiveExercise ex, WorkoutSet s) {
    final before = ex.sets.where((x) => x.completed && x.completedAt != null && x.setType == null && x.position < s.position).lastOrNull;
    return before == null ? null : ref.read(restTimerProvider).takeSkip(before.completedAt!);
  }

  /// A good override (heavier than suggested, inside the range at the prescribed effort): a short, varied word of praise,
  /// at most once per exercise and twice per workout.
  Future<void> _maybePraise(ActiveSession session, ActiveExercise ex, int setId) async {
    final row = await ref.read(sessionRepositoryProvider).workoutSet(setId);
    if (row == null || !mounted) return;
    final logged = loggedSetFromRow(row, repMin: ex.row.repMin, repMax: ex.row.repMax, rir: ex.row.targetRir);
    final state = ref.read(praiseProvider)[session.session.id] ?? const PraiseState();
    final message = const PraisePolicy().next(
      set: logged,
      exerciseKey: ex.row.id,
      praisedExercises: state.exercises,
      given: state.count,
      seed: session.session.id,
    );
    if (message == null) return;
    // Spotter says it in its own voice instead.
    final spotter = ref.read(currentCompanionSettingsProvider);
    if (spotter.enabled && !spotter.mutedFor(session.session.id)) return;
    ref.read(praiseProvider.notifier).record(session.session.id, ex.row.id);
    Haptics.tap();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        key: const ValueKey('praise-snackbar'),
        duration: const Duration(seconds: 3),
        persist: false,
        content: Row(children: [
          Icon(Icons.trending_up_rounded, color: AppColors.green),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ]),
      ));
  }

  /// A working set clearly lighter than your recent best (at least one available step) done at the
  /// top of its range looks like a deliberate step down: offer a form reset, once per exercise.
  Future<void> _maybeOfferFormReset(ActiveExercise ex, WorkoutSet s) async {
    if (!s.isWorkingSet || !mounted) return;
    final gym = ref.read(gymRepositoryProvider);
    if ((await gym.formResetOffered()).contains(ex.row.id) || !mounted) return;
    final logs = ref.read(historyProvider).value?.logsFor(ex.row.exerciseId).where((l) => l.hasWorkingSets).toList() ?? const [];
    if (logs.isEmpty) return;
    final recentBest = logs.sublist(math.max(0, logs.length - 3)).map((l) => l.topWeight).reduce(math.max);
    final step = ref.read(exerciseGridProvider(ex.row.exerciseId))?.previous(recentBest);
    final reset = ref.read(formResetsProvider).value?[ex.row.exerciseId];
    final top = s.targetRepMax ?? ex.row.repMax;
    if (step == null || s.weight > step + 0.01 || s.reps < top) return;
    if (reset != null && (reset.weight - s.weight).abs() < 0.01) return;
    await gym.markFormResetOffered(ex.row.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
      key: const ValueKey('form-reset-snackbar'),
      // Gone after 3 s on its own. Flutter keeps a snackbar that has an action on screen forever unless
      // `persist` is false, which is why this one used to stay until dismissed.
      duration: const Duration(seconds: 3),
      persist: false,
      dismissDirection: DismissDirection.horizontal,
      content: Text('${formatKg(s.weight)} $unitLabel × ${s.reps}, lighter than your recent ${formatKg(recentBest)} $unitLabel. Fixing form?'),
      action: SnackBarAction(label: 'Form reset', onPressed: () => _exerciseMenuById(ex.row.id, 'form-reset')),
    ));
  }

  Future<void> _exerciseMenuById(int sessionExerciseId, String action) async {
    final session = ref.read(activeSessionProvider).value;
    final ex = session?.exercises.where((e) => e.row.id == sessionExerciseId).firstOrNull;
    final catalog = ref.read(catalogProvider).value;
    if (session == null || ex == null || catalog == null) return;
    await _exerciseMenu(session, ex, catalog, action);
  }

  /// Rest after working sets (section 6): none before a drop set or a hold, 5 s before a myo-rep cycle,
  /// and in a superset none until the round is done (one set of each partner), then the longest rest of
  /// the group.
  Future<void> _startRest(ActiveSession session, ActiveExercise ex, WorkoutSet s) async {
    final timer = ref.read(restTimerProvider);
    // Completing a set means the next one started: a rest still running from the one before is over (its
    // Live Activity with it), whether or not this set starts a rest of its own.
    if (!ex.row.restEnabled) return timer.stop();
    if (s.isWarmup) {
      // Warm-ups: no timer between them; one 1:30 rest after the last one, before the first working set.
      final rest = WarmupRest.after(ex.sets, s);
      return rest == null ? timer.stop() : timer.start(rest, preview: _restPreview(session, ex, s), setId: s.id);
    }
    final idx = ex.sets.indexWhere((x) => x.id == s.id);
    final nextSet = idx >= 0 && idx + 1 < ex.sets.length ? ex.sets[idx + 1] : null;
    if (nextSet != null && nextSet.isFollowUp) {
      return nextSet.kind == SetKind.myo ? timer.start(myoRestSeconds, preview: _restPreview(session, ex, s), setId: s.id) : timer.stop();
    }
    var seconds = ex.row.restSeconds;
    final group = ex.row.supersetGroup;
    if (group != null) {
      final members = session.exercises.where((e) => e.row.supersetGroup == group).toList();
      if (!supersetRoundDone(members, ex.row.id, s.id)) return timer.stop();
      seconds = members.map((e) => e.row.restSeconds).reduce((a, b) => a > b ? a : b);
    }
    await timer.start(seconds, preview: _restPreview(session, ex, s), setId: s.id);
  }

  /// The Live Activity's text: the exercise and set that come after this rest.
  RestPreview _restPreview(ActiveSession session, ActiveExercise ex, WorkoutSet done) {
    final catalog = ref.read(catalogProvider).value ?? const {};
    String nameOf(ActiveExercise e) => e.row.displayName ?? catalog[e.row.exerciseId]?.name ?? e.row.exerciseId;
    final next = nextSetAfter(session, ex, done);
    return RestPreview(
      workoutName: session.session.name,
      exerciseName: next == null ? 'Workout' : nameOf(next.exercise),
      nextTarget: next == null ? 'Last set done. Finish when ready.' : nextLabel(next.exercise, next.set),
    );
  }

  Future<OverrideReason?> _askReason(WorkoutSet s) => showAppSheet<OverrideReason>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => SheetBody(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          children: [
            Text('Heavier than suggested and short of the range', style: AppType.title),
            const SizedBox(height: 6),
            Text(
              '${formatKg(s.weight)} $unitLabel vs ${formatKg(s.suggestedWeight ?? 0)} $unitLabel suggested, ${s.reps} reps. '
              'This set won\'t count for ranks or PRs. Why the extra weight?',
              style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            for (final r in OverrideReason.values)
              ListTile(contentPadding: EdgeInsets.zero, title: Text(r.label), onTap: () => Navigator.of(ctx).pop(r)),
          ],
        ),
      );

  // ---------------------------------------------------------------------------
  // Exercise menu
  // ---------------------------------------------------------------------------

  Future<void> _exerciseMenu(ActiveSession session, ActiveExercise ex, Map<String, ExerciseInfo> catalog, String action) async {
    await _commit(); // a typed value is never lost to a menu action
    if (!mounted) return;
    final repo = ref.read(sessionRepositoryProvider);
    switch (action) {
      case 'replace':
        await _replace(ex, catalog);
      case 'superset':
        if (ex.row.supersetGroup != null) {
          await repo.leaveSuperset(ex.row.id);
          final rest = session.exercises.where((e) => e.row.supersetGroup == ex.row.supersetGroup && e.row.id != ex.row.id).toList();
          if (rest.length == 1) await repo.leaveSuperset(rest.single.row.id);
          return;
        }
        final others = session.exercises.where((e) => e.row.id != ex.row.id).toList();
        final picked = await showAppSheet<ActiveExercise>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (ctx) => SheetBody(
            header: const ListTile(title: Text('Superset with…')),
            children: [
              for (final o in others)
                ListTile(
                  key: ValueKey('superset-with-${o.row.id}'),
                  title: Text(o.row.displayName ?? catalog[o.row.exerciseId]?.name ?? o.row.exerciseId),
                  onTap: () => Navigator.of(ctx).pop(o),
                ),
            ],
          ),
        );
        if (picked != null) await repo.superset(ex, picked);
      case 'targets':
        await _targetReps(ex, catalog);
      case 'form-reset':
        await _formReset(ex, catalog);
      case 'weight-steps':
        final info = catalog[ex.row.exerciseId];
        final gymRepo = ref.read(gymRepositoryProvider);
        final g = await gymRepo.load();
        if (!mounted || info == null) return;
        final choice = await editLoad(
          context,
          title: 'Weight steps · ${ex.row.displayName ?? info.name}',
          current: g.typeFor(info.id, loadTypeOf(info)),
          stack: g.stackFor(info.id),
          plate: g.smallestPlate,
          maxLoad: g.maxLoads[info.id],
          plateSpec: g.plateSpecs[info.id] ?? g.plateSpecFor(info.id, g.typeFor(info.id, loadTypeOf(info))),
        );
        if (choice == null) return;
        if (choice.reset) {
          await gymRepo.setStack(info.id, null);
          await gymRepo.setLoadType(info.id, null);
          await gymRepo.setMaxLoad(info.id, null);
          await gymRepo.setPlateSpec(info.id, null);
        } else {
          await gymRepo.setLoadType(info.id, choice.type);
          await gymRepo.setStack(info.id, choice.stack);
          await gymRepo.setMaxLoad(info.id, choice.maxLoad);
          await gymRepo.setPlateSpec(info.id, choice.plate);
        }
      case 'reorder':
        await _reorderSheet(session, catalog);
      case 'notes':
        final notes = await promptText(context, title: 'Exercise notes', initial: ex.row.notes, maxLines: 3);
        if (notes != null) await repo.setExerciseNotes(ex.row.id, notes);
      case 'howto':
        await showFormCheckSheet(context, ex.row.exerciseId);
      case 'up' || 'down':
        final ids = session.exercises.map((e) => e.row.id).toList();
        final i = ids.indexOf(ex.row.id);
        final j = action == 'up' ? i - 1 : i + 1;
        if (j < 0 || j >= ids.length) return;
        ids
          ..removeAt(i)
          ..insert(j, ex.row.id);
        await repo.reorderExercises(ids);
      case 'remove':
        final ok = await confirm(context, title: 'Remove exercise?', message: 'Its sets in this workout will be deleted.', action: 'Remove', destructive: true);
        if (ok) await repo.removeExercise(ex.row.id);
    }
  }

  /// Target reps for this exercise's working sets, this workout only (offered to the routine at Finish).
  Future<void> _targetReps(ActiveExercise ex, Map<String, ExerciseInfo> catalog) async {
    var min = ex.row.repMin, max = ex.row.repMax;
    final ok = await showAppSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Target reps · ${ex.row.displayName ?? catalog[ex.row.exerciseId]?.name ?? ''}', style: AppType.title),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: StepperField(
                    key: const ValueKey('target-min'),
                    label: 'Min reps',
                    value: '$min',
                    onMinus: () => setState(() => min = (min - 1).clamp(1, max)),
                    onPlus: () => setState(() => min = (min + 1).clamp(1, max)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StepperField(
                    key: const ValueKey('target-max'),
                    label: 'Max reps',
                    value: '$max',
                    onMinus: () => setState(() => max = (max - 1).clamp(min, 50)),
                    onPlus: () => setState(() => max = (max + 1).clamp(min, 50)),
                  ),
                ),
              ]),
              const SizedBox(height: 20),
              FilledButton(key: const ValueKey('target-save'), onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save')),
            ]),
          ),
        ),
      ),
    );
    if (ok == true) await ref.read(sessionRepositoryProvider).setTargetReps(ex, RepRange(min, max));
  }

  /// Form reset: progression restarts from a lighter weight you chose on purpose (e.g. to fix form);
  /// heavier older sessions stop triggering reductions. Refreshes today's suggestion when nothing
  /// is logged on the exercise yet.
  Future<void> _formReset(ActiveExercise ex, Map<String, ExerciseInfo> catalog) async {
    final info = catalog[ex.row.exerciseId];
    final history = ref.read(historyProvider).value;
    final logs = history?.logsFor(ex.row.exerciseId).where((l) => l.hasWorkingSets).toList() ?? const [];
    final initial = ex.suggestion?.formResetHint ?? (logs.isEmpty ? ex.sets.firstOrNull?.weight : logs.last.topWeight) ?? 0;
    final w = await promptWeight(context,
        title: 'Form reset', initial: initial, message: 'Progression restarts from this weight; heavier sessions before it stop counting.');
    if (w == null || info == null || !mounted) return;
    // Date it from the last session at (or under) this weight, so that session is the new base.
    final base = logs.lastWhere((l) => l.topWeight <= w + 0.01, orElse: () => ExerciseSessionLog(sessionId: -1, date: ref.read(clockProvider)(), sets: const []));
    await ref.read(gymRepositoryProvider).setFormReset(ex.row.exerciseId, weight: w, at: base.date);
    if (!ex.sets.any((s) => s.completed)) {
      await ref.read(sessionRepositoryProvider).replaceExercise(
            old: ex,
            info: info,
            coach: await ref.read(workoutCoachProvider)(ex.row.sessionId),
            program: await ref.read(programProvider.future),
          );
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Form reset: progression restarts from ${formatKg(w)} $unitLabel')));
  }

  /// Drag to reorder every exercise of the workout at once.
  Future<void> _reorderSheet(ActiveSession session, Map<String, ExerciseInfo> catalog) async {
    final order = [...session.exercises];
    final done = await showAppSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Reorder exercises', style: AppType.title)),
            Flexible(
              child: ReorderableListView(
                shrinkWrap: true,
                onReorderItem: (from, to) => setState(() => order.insert(to, order.removeAt(from))),
                children: [
                  for (final (i, e) in order.indexed)
                    ListTile(
                      key: ValueKey('reorder-${e.row.id}'),
                      title: Text(e.row.displayName ?? catalog[e.row.exerciseId]?.name ?? e.row.exerciseId),
                      trailing: ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle_rounded)),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: FilledButton(key: const ValueKey('reorder-done'), onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Done')),
            ),
          ]),
        ),
      ),
    );
    if (done == true) await ref.read(sessionRepositoryProvider).reorderExercises([for (final e in order) e.row.id]);
  }

  /// If the workout started from a routine and was changed, offers to carry the changes over.
  Future<bool> _confirmFinish(ActiveSession current, Map<String, ExerciseInfo> catalog) async {
    String nameOf(ActiveExercise e) => e.row.displayName ?? catalog[e.row.exerciseId]?.name ?? e.row.exerciseId;
    final done = current.completedWorkingSets;
    final open = [
      for (final e in current.exercises)
        (name: nameOf(e), count: e.sets.where((s) => !s.completed).length),
    ].where((x) => x.count > 0).toList();
    final pending = open.fold<int>(0, (a, x) => a + x.count);
    final elapsed = ref.read(clockProvider)().difference(current.session.startedAt);
    final ok = await showAppSheet<bool>(
      context: context,
      builder: (ctx) => AppSheet(
        title: 'Finish now?',
        children: [
          Row(children: [
            Expanded(child: _FinishStat(key: const ValueKey('finish-sets'), value: '$done', label: 'sets done')),
            const SizedBox(width: 10),
            Expanded(child: _FinishStat(value: '${current.exercises.length}', label: 'exercises')),
            const SizedBox(width: 10),
            Expanded(child: _FinishStat(value: formatClock(elapsed), label: 'time')),
          ]),
          const SizedBox(height: 14),
          if (pending > 0)
            Container(
              key: const ValueKey('finish-pending'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(Radii.control)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(child: Text('$pending set${pending == 1 ? '' : 's'} not done. They will not be saved.', style: AppType.body.copyWith(fontWeight: FontWeight.w600))),
                ]),
                const SizedBox(height: 6),
                for (final x in open.take(6)) Text('${x.name}: ${x.count}', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
                if (open.length > 6) Text('and ${open.length - 6} more', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
              ]),
            )
          else
            Text('Every set is done.', style: AppType.body.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 18),
          SButton(key: const ValueKey('finish-confirm'), label: 'Finish workout', onPressed: () => Navigator.of(ctx).pop(true)),
          const SizedBox(height: 8),
          SButton(key: const ValueKey('finish-keep-going'), label: 'Keep going', variant: SButtonVariant.secondary, onPressed: () => Navigator.of(ctx).pop(false)),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<bool> _offerRoutineUpdate(ActiveSession session, Map<String, ExerciseInfo> catalog) async {
    final routineId = session.session.routineId;
    if (routineId == null) return true;
    final db = ref.read(databaseProvider);
    final rows = await routineRows(db, routineId);
    if (rows.isEmpty && session.exercises.isEmpty) return true;
    // The routine was deleted since the workout started.
    if (!await routineExists(db, routineId)) return true;
    // Started before schema v8 (no links): nothing reliable to compare.
    if (rows.isNotEmpty && session.exercises.every((e) => e.row.routineExerciseId == null)) return true;
    final diff = diffSessionAgainstRoutine(session: session.exercises, routine: rows, catalog: catalog);
    if (diff.isEmpty || !mounted) return true;
    final choice = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update routine?'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('This workout differs from the routine:'),
            const SizedBox(height: 8),
            for (final l in diff.lines) Text('• $l', style: AppType.bodyS),
          ]),
        ),
        actions: [
          TextButton(key: const ValueKey('keep-routine'), onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keep routine as is')),
          FilledButton(key: const ValueKey('update-routine'), onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Update routine')),
        ],
      ),
    );
    if (choice == null) return false; // dismissed: stay in the workout
    if (choice) {
      await updateRoutineFromSession(
        db: db,
        routineId: routineId,
        session: session.exercises,
        catalog: catalog,
        program: await ref.read(programProvider.future),
      );
    }
    return true;
  }

  /// Program substitutions first (resolved to library exercises), then a library search.
  Future<void> _replace(ActiveExercise ex, Map<String, ExerciseInfo> catalog) async {
    final program = await ref.read(programProvider.future);
    if (!mounted) return;
    final slots = decodeSlots(ex.row.programSlots);
    final slot = slots.isEmpty ? null : program.slot(slots.first);
    final resolved = programOptions(slot, catalog.values);
    final id = await pickReplacement(
      context,
      name: ex.row.displayName ?? catalog[ex.row.exerciseId]?.name ?? '',
      currentExerciseId: ex.row.exerciseId,
      slot: slot,
      options: resolved,
    );
    if (!mounted) return;
    final info = id == null ? null : catalog[id];
    if (info == null || !mounted) return;
    // Sets already logged belong to the exercise they were logged on, unless you say otherwise (default: they stay).
    var move = false;
    if (ex.sets.any((s) => s.completed)) {
      final oldName = ex.row.displayName ?? catalog[ex.row.exerciseId]?.name ?? 'the original';
      final answer = await showAppDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const ValueKey('move-logged-dialog'),
          title: const Text('Move logged sets to the new exercise?'),
          content: Text('Sets you already logged stay with $oldName unless you move them to ${info.name}.'),
          actions: [
            TextButton(key: const ValueKey('move-logged-no'), onPressed: () => Navigator.of(ctx).pop(false), child: Text('No, keep with $oldName')),
            TextButton(key: const ValueKey('move-logged-yes'), onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Move them')),
          ],
        ),
      );
      if (answer == null || !mounted) return;
      move = answer;
    }
    final settings = ref.read(currentSettingsProvider);
    final oldInfo = catalog[ex.row.exerciseId];
    await ref.read(sessionRepositoryProvider).replaceExercise(
          old: ex,
          info: info,
          coach: await ref.read(workoutCoachProvider)(ex.row.sessionId),
          program: program,
          moveLoggedSets: move,
          // A different kind of lift rests differently: the rest timer follows the new exercise.
          restSeconds: oldInfo != null && oldInfo.isCompound != info.isCompound
              ? (info.isCompound ? settings.defaultRestCompound : settings.defaultRestIsolation)
              : null,
        );
  }

  // ---------------------------------------------------------------------------
  // Session
  // ---------------------------------------------------------------------------

  /// Collapses the workout to the mini bar over the tabs; it keeps running.
  Future<void> _minimize() async {
    await _closeKeypad();
    await _saveNotes();
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  Future<void> _rename(ActiveSession session) async {
    final name = await promptText(context, title: 'Workout name', initial: session.session.name);
    if (name != null && name.trim().isNotEmpty) await ref.read(sessionRepositoryProvider).renameSession(session.session.id, name.trim());
  }

  Future<void> _addExercise(ActiveSession session) async {
    await _closeKeypad();
    if (!mounted) return;
    final id = await context.push<String>(Routes.pickExercise);
    if (id == null || !mounted) return;
    final catalog = await ref.read(catalogProvider.future);
    final info = catalog[id];
    if (info == null) return;
    final settings = ref.read(currentSettingsProvider);
    final coach = await ref.read(workoutCoachProvider)(session.session.id);
    await ref.read(sessionRepositoryProvider).addExercise(
          sessionId: session.session.id,
          info: info,
          range: info.defaultRange(compound: settings.compoundRange, isolation: settings.isolationRange),
          targetSets: 1, // an added exercise starts with one working set; ADD SET adds more
          restSeconds: info.isCompound ? settings.defaultRestCompound : settings.defaultRestIsolation,
          targetRir: settings.defaultRir,
          coach: coach,
        );
  }

  Future<void> _discard(ActiveSession session) async {
    final ok = await confirm(context, title: 'Discard workout?', message: 'All sets logged in this session will be deleted.', action: 'Discard', destructive: true);
    if (!ok || !mounted) return;
    _leaving = true;
    await ref.read(restTimerProvider).stop();
    await ref.read(sessionRepositoryProvider).discard(session.session.id);
    if (mounted) context.go(Routes.home);
  }

  Future<void> _finish(ActiveSession session, Map<String, ExerciseInfo> catalog) async {
    // Whatever is typed is saved first. A set that was typed into but never ✓'d is a set that was done
    // (you typed its numbers): it's logged as such rather than dropped with the untouched ones.
    final typedSetId = await _commit() ?? _pendingTypedSetId;
    await _closeKeypad(commit: false);
    await _saveNotes();
    final repo = ref.read(sessionRepositoryProvider);
    var current = await repo.loadActive() ?? session;
    if (typedSetId != null) {
      final ex = current.exercises.where((e) => e.sets.any((x) => x.id == typedSetId)).firstOrNull;
      final typed = ex?.sets.where((x) => x.id == typedSetId).firstOrNull;
      if (ex != null && typed != null && !typed.completed) {
        await _complete(current, ex, typed, quiet: true);
        current = await repo.loadActive() ?? current;
      }
    }
    if (!mounted) return;
    final done = current.completedWorkingSets;
    if (done == 0) {
      final discard = await confirm(context,
          title: 'No working sets completed',
          message: 'Complete at least one working set to finish, or discard this workout.',
          action: 'Discard',
          destructive: true);
      if (discard) await _discard(current);
      return;
    }
    // Everything ticked: no question. Otherwise a sheet says which sets would be dropped.
    if (current.exercises.any((e) => e.sets.any((s) => !s.isWarmup && !s.completed)) && !await _confirmFinish(current, catalog)) return;
    if (!mounted) return;
    if (!await _offerRoutineUpdate(current, catalog) || !mounted) return;
    setState(() {
      _finishing = true;
      _last = current;
    });
    _patience = Timer(const Duration(milliseconds: 400), () => setState(() => _savingSlowly = true));
    try {
      await ref.read(restTimerProvider).stop();
      final summary = await ref.read(finishServiceProvider).finish(
            sessionId: current.session.id,
            now: ref.read(clockProvider)(),
            catalog: catalog,
            settings: ref.read(currentSettingsProvider),
            health: ref.read(healthSourceProvider),
          );
      ref.read(lastSummaryProvider.notifier).set(summary);
      if (mounted) context.pushReplacement(Routes.summary);
    } catch (e, st) {
      ErrorLog.instance.recordCaught(e, st);
      if (mounted) {
        setState(() => _finishing = _savingSlowly = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not finish: $e')));
      }
    } finally {
      _patience?.cancel();
    }
  }
}

/// A soft mint halo that breathes around its child while [ready] (a steady halo under Reduce Motion); nothing otherwise.
class _ReadyGlow extends StatefulWidget {
  const _ReadyGlow({required this.ready, required this.child});
  final bool ready;
  final Widget child;

  @override
  State<_ReadyGlow> createState() => _ReadyGlowState();
}

class _ReadyGlowState extends State<_ReadyGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_ReadyGlow old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final breathe = widget.ready && !reduceMotion(context);
    if (breathe && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!breathe && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mint = context.tokens.mint;
    // The same tree whether it glows or not: the light comes up and goes down, the button never changes place.
    return FollowValue(
      value: widget.ready ? 1 : 0,
      builder: (context, on) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final v = reduceMotion(context) ? 0.6 : Curves.easeInOut.transform(_c.value);
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.control),
              boxShadow: on == 0 ? null : [BoxShadow(color: mint.withValues(alpha: (0.18 + 0.32 * v) * on), blurRadius: 8 + 12 * v, spreadRadius: 1 * v)],
            ),
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _FinishStat extends StatelessWidget {
  const _FinishStat({super.key, required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(Radii.control)),
      child: Column(children: [
        Text(value, style: AppType.number.copyWith(fontSize: 24)),
        Text(label, style: AppType.caption.copyWith(color: t.textSecondary)),
      ]),
    );
  }
}

/// One line, informational only: primary muscles of this routine that are still Fatigued.
class _FatigueHeadsUp extends ConsumerWidget {
  const _FatigueHeadsUp({required this.show, required this.session, required this.catalog, required this.onDismiss});
  final bool show;
  final ActiveSession session;
  final Map<String, ExerciseInfo> catalog;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(recoveryProvider);
    final fatigued = !show || r == null ? null : fatiguedPrimaries(r, [for (final e in session.exercises) ?catalog[e.row.exerciseId]?.targets]);
    return Reveal(child: fatigued == null || fatigued.isEmpty ? null : _card(muscleNames(fatigued)));
  }

  Widget _card(String muscles) => Container(
      key: const ValueKey('fatigue-heads-up'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.35)),
      ),
      child: Row(children: [
        Icon(Icons.healing_rounded, size: 18, color: AppColors.red),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Heads-up: $muscles still fatigued',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.bodyS.copyWith(fontSize: 13),
          ),
        ),
        IconButton(
          tooltip: 'Dismiss',
          visualDensity: VisualDensity.compact,
          onPressed: onDismiss,
          icon: Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondary),
        ),
      ]),
    );
}
