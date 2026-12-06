import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/equipment.dart';
import '../../../core/domain/training.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../coach/data/coach_context.dart' show loadTypeOf;
import '../../coach/domain/suggestion_engine.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/domain/load_kinds.dart';
import '../../program/data/program_repository.dart';
import '../../ranks/presentation/rank_row.dart';
import '../../library/presentation/exercise_thumb.dart';
import '../data/history_repository.dart' show loggedSetFromRow;
import '../data/session_repository.dart';
import '../domain/drop_suggestions.dart';
import '../domain/set_kinds.dart';
import 'keypad.dart';
import 'plate_sheet.dart';
import 'swipe_set_row.dart';

/// What the block needs from the screen for the keypad and supersets.
class BlockContext {
  const BlockContext({
    required this.focused,
    required this.buffer,
    required this.edited,
    required this.cellKey,
    required this.onFocus,
    required this.onComplete,
    required this.onCommit,
    required this.onTapOutside,
    required this.onCopyPrev,
    required this.hideWarmups,
    required this.onToggleWarmups,
    required this.supersetLabel,
    this.supersetRestNote,
    required this.supersetColor,
    required this.onMenu,
    this.activeSetId,
    this.upNextSetId,
  });

  final KeypadTarget? focused;
  final KeypadBuffer? buffer;
  final Set<KeypadTarget> edited;
  final GlobalKey Function(KeypadTarget) cellKey;
  final ValueChanged<KeypadTarget> onFocus;
  final Future<void> Function(WorkoutSet set) onComplete;

  /// Writes whatever is typed on the keypad and closes it (before anything that hides or leaves a cell).
  final Future<void> Function() onCommit;

  /// A tap outside the set table and the keypad: the keypad closes, keeping what was typed.
  final Future<void> Function() onTapOutside;

  /// PREV tap: replaces the set's KG and REPS with the previous session's, discarding anything typed.
  final Future<void> Function(WorkoutSet set, LoggedSet prev) onCopyPrev;
  final bool hideWarmups;
  final VoidCallback onToggleWarmups;

  /// "A1" etc. when in a superset.
  final String? supersetLabel;

  /// In a superset, the program's rest rule instead of a per-exercise timer: "No rest → A2" on the
  /// first of a pair, "Rest 1:00 after the round" on the last.
  final String? supersetRestNote;
  final Color? supersetColor;
  final Future<void> Function(String action) onMenu;

  /// The set being worked on: highlighted (mint accent, larger inputs).
  final int? activeSetId;

  /// While resting: the set that comes next, labelled "Up next".
  final int? upNextSetId;
}

/// Previous session's sets of an exercise, matched by kind and order (warm-up i ↔ warm-up i,
/// working i ↔ working i, drop i ↔ drop i, myo i ↔ myo i, hold i ↔ hold i).
class PrevSets {
  PrevSets(List<LoggedSet> sets) : byKind = _group(sets);

  final Map<SetKind, List<LoggedSet>> byKind;

  static SetKind _kindOf(LoggedSet s) => s.isWarmup
      ? SetKind.warmup
      : s.isDrop
          ? SetKind.drop
          : s.isMyo
              ? SetKind.myo
              : s.isHold
                  ? SetKind.hold
                  : SetKind.working;

  static Map<SetKind, List<LoggedSet>> _group(List<LoggedSet> sets) {
    final out = <SetKind, List<LoggedSet>>{};
    for (final s in sets) {
      (out[_kindOf(s)] ??= []).add(s);
    }
    return out;
  }

  List<LoggedSet> get working => byKind[SetKind.working] ?? const [];

  static final empty = PrevSets(const []);

  LoggedSet? forSet(WorkoutSet s, List<WorkoutSet> all) {
    final list = byKind[s.kind] ?? const [];
    final same = [for (final x in all) if (x.kind == s.kind) x];
    final i = same.indexWhere((x) => x.id == s.id);
    return i >= 0 && i < list.length ? list[i] : null;
  }
}

String loadText(double kg) => kg == 0 ? 'BW' : formatKg(kg);

/// Short tags for the program's techniques.
String techniqueTag(String id) => switch (id) {
      'drop_sets_2x25' => 'DS',
      'myo_reps' => 'MYO',
      'weighted_static_hold_30s' => 'HOLD',
      'lengthened_partials' => 'LP',
      _ => id.substring(0, id.length.clamp(0, 4)).toUpperCase(),
    };

/// One exercise in the active workout: header, rest timer row, rank strip, prescription line and the
/// compact set table (SET | PREV | KG | REPS | EFFORT | ✓).
class ExerciseBlock extends ConsumerStatefulWidget {
  const ExerciseBlock({super.key, required this.exercise, required this.info, required this.ctx});

  final ActiveExercise exercise;
  final ExerciseInfo? info;
  final BlockContext ctx;

  @override
  ConsumerState<ExerciseBlock> createState() => _ExerciseBlockState();
}

class _ExerciseBlockState extends ConsumerState<ExerciseBlock> {
  bool _collapsed = false;
  bool _infoOpen = false;

  /// The sets that were there when the block opened: only sets added later slide in.
  late final Set<int> _initialSets = {for (final s in widget.exercise.sets) s.id};

  ActiveExercise get ex => widget.exercise;
  BlockContext get ctx => widget.ctx;

  @override
  Widget build(BuildContext context) {
    final name = ex.row.displayName ?? widget.info?.name ?? ex.row.exerciseId;
    ref.watch(gymEquipmentProvider); // keeps the grid used by "Add drop" and the keypad live
    final history = ref.watch(historyProvider).value;
    final prevLog = history?.sessions.reversed
        .expand((s) => s.exercises)
        .where((e) => e.exerciseId == ex.row.exerciseId)
        .firstOrNull;
    final prev = prevLog == null ? PrevSets.empty : PrevSets(prevLog.loggedSets);
    final warmups = ex.sets.where((s) => s.isWarmup).length;
    final visible = [for (final s in ex.sets) if (!(ctx.hideWarmups && s.isWarmup)) s];
    final firstRange = ex.sets.where((s) => s.isWorkingSet).map(_rangeOf).firstOrNull;
    var number = 0;
    final numbers = <int, int>{};
    for (final s in ex.sets) {
      if (s.isWorkingSet) numbers[s.id] = ++number;
    }

    final t = context.tokens;
    final working = [for (final x in ex.sets) if (!x.isWarmup) x];
    final doneCount = working.where((x) => x.completed).length;
    // Plate-loaded equipment: what to load for each set, or the change from the set before (follow-ups hang under their set and
    // never move the plates). It follows the weights as logged, so a set you did at another weight changes what comes next.
    // Shown as a chip on the active set only (warm-ups included).
    final plates = _plateMoves();
    // The range or band of each set, shown small inside its REPS cell when it differs from the rep target.
    final hints = <int, String>{};
    var wi = 0;
    for (final s in ex.sets) {
      final h = s.isWorkingSet ? _repsHint(s, ex.suggestion?.target(wi++)) : (s.technique == suggestedDropTechnique && !s.completed ? 'aim ${s.reps}+' : null);
      if (h != null) hints[s.id] = h;
    }

    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SExpand(
        open: !_collapsed,
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
          _restRow(),
          RankRow(
            key: ValueKey('rank-row-${ex.row.id}'),
            exerciseId: ex.row.exerciseId,
            repMin: ex.sets.where((s) => s.isWorkingSet).map((s) => s.targetRepMin).whereType<int>().firstOrNull ?? ex.row.repMin,
            rir: ex.sets.where((s) => s.isWorkingSet).map((s) => s.targetRir).whereType<int>().firstOrNull ?? ex.row.targetRir,
          ),
          _prescription(),
          if (ex.suggestion?.maxReached == true)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Icon(Icons.vertical_align_top_rounded, size: 16, color: t.mint),
                const SizedBox(width: 6),
                Expanded(child: Text(maxReachedMessage, key: ValueKey('max-reached-${ex.row.id}'), style: AppType.bodyS.copyWith(color: t.mint))),
              ]),
            ),
          if (ex.suggestion?.downNote != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.south_east_rounded, size: 16, color: AppColors.warning),
                const SizedBox(width: 6),
                Expanded(child: Text(ex.suggestion!.downNote!, key: ValueKey('down-note-${ex.row.id}'), style: AppType.bodyS.copyWith(color: AppColors.warning))),
              ]),
            ),
          if (ex.suggestion?.stepAdvice != null && !ex.sets.any((s) => s.completed))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.straighten_rounded, size: 16, color: AppColors.warning),
                const SizedBox(width: 6),
                Expanded(child: Text(ex.suggestion!.stepAdvice!, key: ValueKey('step-advice-${ex.row.id}'), style: AppType.bodyS.copyWith(color: AppColors.warning))),
              ]),
            ),
          if (ex.suggestion?.dropNote != null && !ex.sets.any((s) => s.completed))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.south_rounded, size: 16, color: t.textSecondary),
                const SizedBox(width: 6),
                Expanded(child: Text(ex.suggestion!.dropNote!, key: ValueKey('drop-note-${ex.row.id}'), style: AppType.bodyS.copyWith(color: t.textSecondary))),
              ]),
            ),
          if (ex.suggestion?.redOption != null && !ex.sets.any((s) => s.completed))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(ex.suggestion!.redOption!, key: ValueKey('red-option-${ex.row.id}'), style: AppType.bodyS.copyWith(color: AppColors.warning)),
            ),
          if (ex.suggestion?.recoveryInfo != null && !ex.sets.any((s) => s.completed))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('Fatigued: ${ex.suggestion!.recoveryInfo!} (information only)', key: ValueKey('recovery-info-${ex.row.id}'), style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
            ),
          if (ex.suggestion?.lighterOption != null && !ex.sets.any((s) => s.completed))
            Align(
              alignment: Alignment.centerLeft,
              child: SChip(
                key: ValueKey('lighter-option-${ex.row.id}'),
                avatar: const Icon(Icons.remove_circle_outline_rounded, size: 18),
                label: Text('Lighter option: ${formatKg(ex.suggestion!.lighterOption!)} kg'),
                onPressed: () => ref.read(sessionRepositoryProvider).applyLighterOption(ex, ex.suggestion!.lighterOption!),
              ),
            ),
          if (ex.suggestion?.formResetHint != null && !ex.sets.any((s) => s.completed))
            Align(
              alignment: Alignment.centerLeft,
              child: SChip(
                key: ValueKey('form-reset-hint-${ex.row.id}'),
                avatar: const Icon(Icons.restart_alt_rounded, size: 18),
                label: Text('Form reset at ${formatKg(ex.suggestion!.formResetHint!)} kg?'),
                onPressed: () => ctx.onMenu('form-reset'),
              ),
            ),
          SExpand(open: _infoOpen, alignment: Alignment.topLeft, child: _details()),
          const SizedBox(height: 4),
          TapRegion(
            groupId: keypadTapGroup,
            onTapUpOutside: (_) {
              if (ctx.focused != null) ctx.onTapOutside();
            },
            // Rows that come and go (a set added, deleted, warm-ups hidden) move the rest of the card smoothly.
            child: AnimatedSize(
              duration: motion(context, Motion.medium),
              curve: Motion.standard,
              alignment: Alignment.topCenter,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const _TableHeader(),
              if (ctx.hideWarmups && warmups > 0)
                _MutedLine(text: '$warmups warm-up${warmups == 1 ? '' : 's'} hidden', onTap: ctx.onToggleWarmups),
              for (final (i, s) in visible.indexed) ...[
                if (s.completed && s.restSeconds != null && i > 0) _RestMarker(set: s),
                _entering(
                  s.id,
                  _SetRow(
                    key: ValueKey('set-${s.id}'),
                    set: s,
                    above: i > 0 ? visible[i - 1] : null,
                    number: numbers[s.id],
                    higherRep: firstRange != null && s.isWorkingSet && _rangeOf(s) != firstRange ? _rangeOf(s) : null,
                    prev: prev.forSet(s, ex.sets),
                    exerciseRir: ex.row.targetRir,
                    assisted: isAssisted(ex.row.exerciseId),
                    ctx: ctx,
                    onSetMenu: () => _setMenu(s),
                    repsHint: hints[s.id],
                    plate: ctx.activeSetId == s.id && !s.completed ? plates[s.id] : null,
                  ),
                ),
                // End of a drop / myo chain: one tap for another drop or cycle.
                if ((s.kind == SetKind.drop || s.kind == SetKind.myo) && s.completed && (i + 1 == visible.length || visible[i + 1].kind != s.kind))
                  _MoreFollowUp(
                    buttonKey: ValueKey('more-${s.kind.id}-${s.id}'),
                    kind: s.kind,
                    onTap: () => _addFollowUp(s, s.kind),
                  ),
              ],
              Row(children: [
                Expanded(
                  child: TextButton.icon(
                    key: ValueKey('add-set-${ex.row.id}'),
                    onPressed: () => ref.read(sessionRepositoryProvider).addSet(ex),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('ADD SET'),
                  ),
                ),
                if (warmups > 0)
                  TextButton(
                    onPressed: ctx.onToggleWarmups,
                    child: Text(ctx.hideWarmups ? 'Show warm-ups' : 'Hide warm-ups', style: TextStyle(color: t.textSecondary)),
                  ),
              ]),
            ]),
            ),
          ),
      ],
        ),
      ),
      // Collapsed: a little air under the header.
      AnimatedContainer(duration: motion(context, Motion.medium), curve: Motion.standard, height: _collapsed ? 8 : 0),
    ]);

    // One exercise = one pinned header (stays visible while its sets scroll) and the card body under it.
    final accent = ctx.supersetColor;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(t.screenMargin, 0, t.screenMargin, 12),
      sliver: SliverMainAxisGroup(slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _PinnedHeader(
            height: _headerHeight,
            child: Stack(children: [
              Padding(padding: EdgeInsets.fromLTRB(accent != null ? 14 : 12, 0, 4, 0), child: _header(name, doneCount, working.length)),
              if (accent != null) Positioned(left: 0, top: 0, bottom: 0, width: 5, child: ColoredBox(color: accent)),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Container(
            decoration: BoxDecoration(color: t.card, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(Radii.card))),
            clipBehavior: Clip.antiAlias,
            child: Stack(children: [
              Padding(padding: EdgeInsets.fromLTRB(accent != null ? 16 : 12, 0, 8, 4), child: body),
              if (accent != null) Positioned(left: 0, top: 0, bottom: 0, width: 5, child: ColoredBox(key: ValueKey('superset-bar-${ex.row.id}'), color: accent)),
            ]),
          ),
        ),
      ]),
    );
  }

  static const double _headerHeight = 68;

  /// A set that was added after the block opened fades up into its place (once); the sets it opened with are simply there.
  Widget _entering(int setId, Widget row) => _initialSets.contains(setId) ? row : FadeUp(key: ValueKey('enter-$setId'), child: row);

  /// Plate change per set id for plate-loaded equipment ("Load 15 / side", "+5 / side", "−2.5 / side"). None for stacks, cables,
  /// dumbbells and assisted machines.
  Map<int, PlatePlan> _plateMoves() {
    final info = widget.info;
    final gym = ref.read(gymEquipmentProvider).value;
    if (info == null || gym == null) return const {};
    final model = gym.modelFor(info.id, gym.resolveType(info.id, kind: info.equipmentKind, type: loadTypeOf(info), assisted: isAssisted(info.id)));
    if (!model.plateBased) return const {};
    final sets = [for (final s in ex.sets) if (!s.kind.isFollowUp && s.weight > 0) s];
    final chain = model.chain([for (final s in sets) s.weight]);
    final spec = model.plate!;
    return {
      for (var i = 0; i < sets.length; i++)
        if (chain[i] != null)
          sets[i].id: PlatePlan(
            move: chain[i]!,
            weight: sets[i].weight,
            previousWeight: i > 0 ? sets[i - 1].weight : null,
            base: spec.baseIncluded ? spec.base : 0,
          ),
    };
  }

  /// "18–22" for a band slot, "8–12" for a range: shown inside the REPS cell, only when it differs from the rep target.
  String? _repsHint(WorkoutSet s, SetTarget? t) {
    final band = t?.band;
    final lo = band?.min ?? s.targetRepMin ?? ex.row.repMin, hi = band?.max ?? s.targetRepMax ?? ex.row.repMax;
    final text = lo == hi ? '$lo' : '$lo–$hi';
    return text == '${s.reps}' ? null : text;
  }

  static RepRange? _rangeOf(WorkoutSet s) =>
      s.targetRepMin == null || s.targetRepMax == null ? null : RepRange(s.targetRepMin!, s.targetRepMax!);

  Widget _header(String name, int done, int total) {
    final t = context.tokens;
    return Row(children: [
      if (widget.info != null)
        Pressable(
          key: ValueKey('exercise-thumb-${ex.row.id}'),
          onTap: _openExercise,
          semanticLabel: 'Open $name',
          child: ExerciseThumb(exercise: widget.info!, size: 44, radius: 12),
        )
      else
        const SizedBox(width: 44, height: 44),
      const SizedBox(width: 12),
      if (ctx.supersetLabel != null)
        Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(color: ctx.supersetColor!.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(7)),
          child: Text(ctx.supersetLabel!, key: ValueKey('superset-label-${ex.row.id}'), style: AppType.label.copyWith(color: ctx.supersetColor, letterSpacing: 0.5)),
        ),
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            key: ValueKey('exercise-name-tap-${ex.row.id}'),
            onTap: _openExercise,
            child: Text(name, key: ValueKey('exercise-name-${ex.row.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 17, color: t.text)),
          ),
          const SizedBox(height: 4),
          Row(children: [
            // The count bumps as it changes; mint once every set is done.
            Bump(
              trigger: done,
              child: Text('$done / $total sets', key: ValueKey('exercise-progress-${ex.row.id}'), style: AppType.caption.copyWith(color: done == total && total > 0 ? t.mint : t.textSecondary, fontFeatures: AppType.tabular)),
            ),
            const SizedBox(width: 8),
            Expanded(child: SProgressBar(value: total == 0 ? 0 : done / total, height: 4, semanticLabel: 'Sets done')),
            const SizedBox(width: 6),
          ]),
        ]),
      ),
      IconButton(
        tooltip: _collapsed ? 'Expand' : 'Collapse',
        onPressed: () async {
          // A typed value must never go down with a hidden cell.
          await ctx.onCommit();
          if (mounted) setState(() => _collapsed = !_collapsed);
        },
        icon: TurnChevron(open: !_collapsed, color: t.textSecondary),
      ),
      PopupMenuButton<String>(
        key: ValueKey('menu-${ex.row.id}'),
        tooltip: 'Exercise menu',
        color: t.raised,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
        icon: Icon(Icons.more_vert_rounded, color: t.textSecondary),
        onSelected: ctx.onMenu,
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'replace', child: Text('Replace')),
          PopupMenuItem(value: 'superset', child: Text(ex.row.supersetGroup == null ? 'Superset with…' : 'Remove from superset')),
          const PopupMenuItem(value: 'targets', child: Text('Target reps')),
          const PopupMenuItem(value: 'form-reset', child: Text('Form reset…')),
          if (widget.info?.equipmentKind != EquipmentKind.dumbbell && widget.info?.equipmentKind != EquipmentKind.bodyweight)
            const PopupMenuItem(value: 'weight-steps', child: Text('Weight steps…')),
          const PopupMenuItem(value: 'notes', child: Text('Notes')),
          const PopupMenuItem(value: 'howto', child: Text('How to')),
          const PopupMenuItem(value: 'up', child: Text('Move up')),
          const PopupMenuItem(value: 'down', child: Text('Move down')),
          const PopupMenuItem(value: 'reorder', child: Text('Reorder exercises')),
          const PopupMenuItem(value: 'remove', child: Text('Remove')),
        ],
      ),
    ]);
  }

  /// The exercise's details page on top of the running workout: back returns right here.
  Future<void> _openExercise() async {
    await ctx.onCommit(); // a typed value is written before the screen is covered
    if (mounted) context.push(Routes.exercise(ex.row.exerciseId));
  }

  /// "Rest 2:00 ✎" and the on/off switch. The label takes all the width the switch leaves (it was a Flexible next to a Spacer, which
  /// split the row in half and cut "Rest Timer 2:00" to "Rest Timer 2:…"); tap targets are at least 44 pt tall.
  Widget _restRow() {
    final on = ex.row.restEnabled;
    final text = ctx.supersetRestNote ?? 'Rest ${formatClock(Duration(seconds: ex.row.restSeconds))}';
    return Row(children: [
      const Icon(Icons.timer_outlined, size: 18, color: AppColors.textSecondary),
      const SizedBox(width: 6),
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            key: ValueKey('rest-edit-${ex.row.id}'),
            onTap: _editRest,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text(
                    text,
                    key: ValueKey('rest-text-${ex.row.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.bodyS.copyWith(color: on ? AppColors.textPrimary : AppColors.textTertiary, fontFeatures: AppType.tabular),
                  ),
                ),
                // A real icon says "editable" (it was a pencil character in the text).
                if (ctx.supersetRestNote == null || !ctx.supersetRestNote!.startsWith('No rest')) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.edit_rounded, key: ValueKey('rest-pencil-${ex.row.id}'), size: 14, color: AppColors.textTertiary),
                  const SizedBox(width: 6),
                ],
              ]),
            ),
          ),
        ),
      ),
      SizedBox(
        height: 44,
        child: Transform.scale(
          scale: 0.72,
          child: Switch(
            key: ValueKey('rest-switch-${ex.row.id}'),
            value: on,
            onChanged: (v) => ref.read(sessionRepositoryProvider).setRest(ex.row.id, enabled: v),
          ),
        ),
      ),
    ]);
  }

  Future<void> _editRest() async {
    const options = [30, 60, 90, 120, 150, 180, 240, 300];
    final picked = await showAppSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SheetBody(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in options)
              SChip(
                label: Text(formatClock(Duration(seconds: o))),
                selected: o == ex.row.restSeconds,
                onSelected: (_) => Navigator.of(ctx).pop(o),
              ),
          ]),
        ],
      ),
    );
    if (picked != null) await ref.read(sessionRepositoryProvider).setRest(ex.row.id, seconds: picked);
  }

  /// "2×4–6 · 1×20 · last set to failure", with ⓘ for the program notes and the coach's why.
  Widget _prescription() {
    final sug = ex.suggestion;
    final working = [for (final s in ex.sets) if (s.isWorkingSet) s];
    final parts = <String>[];
    RepRange? cur;
    var count = 0;
    void flush() {
      if (count > 0) parts.add('$count×${cur ?? ex.range}');
    }

    for (final s in working) {
      final r = _rangeOf(s) ?? ex.range;
      if (r != cur) {
        flush();
        cur = r;
        count = 0;
      }
      count++;
    }
    flush();
    final rirs = [for (final s in working) s.targetRir ?? ex.row.targetRir];
    String effort;
    if (rirs.isEmpty) {
      effort = '';
    } else if (rirs.every((r) => r == 0)) {
      effort = 'all sets to failure';
    } else if (rirs.last == 0) {
      effort = 'last set to failure';
    } else {
      effort = '${rirs.first} left in the tank';
    }
    final technique = working.map((s) => s.technique).whereType<String>().firstOrNull;
    final program = ref.watch(programProvider).value;
    final techName = technique == null ? null : (program?.techniques[technique]?.name ?? technique);
    final calibration = sug?.rampUp == true;
    final line = calibration
        ? 'Calibration: ramp up each set, stop 2 reps short'
        : [...parts, if (effort.isNotEmpty) effort, if (techName != null) 'last set: $techName'].join(' · ');
    // Holding before a big jump: the progress toward it, inside the prescription area (its ⓘ explains it in the why).
    final ready = sug?.readyLine;
    return InkWell(
      key: ValueKey('prescription-${ex.row.id}'),
      onTap: () => setState(() => _infoOpen = !_infoOpen),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(line, style: AppType.bodyS.copyWith(color: calibration ? AppColors.accent : AppColors.textSecondary)),
                if (ready != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(ready,
                        key: ValueKey('jump-ready-${ex.row.id}'),
                        style: AppType.bodyS.copyWith(fontSize: 12, color: context.tokens.mint, fontFeatures: AppType.tabular)),
                  ),
              ]),
            ),
            // The one ⓘ of the card: program notes and the coach's why. 44 × 44 tap area through the whole line.
            SizedBox(
              width: 32,
              child: AnimatedSwitcher(
                duration: motion(context, Motion.fast),
                child: Icon(_infoOpen ? Icons.info_rounded : Icons.info_outline_rounded,
                    key: ValueKey('prescription-info-${ex.row.id}-$_infoOpen'), size: 18, color: _infoOpen ? AppColors.primary : AppColors.textTertiary),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _details() {
    final sug = ex.suggestion;
    final slots = decodeSlots(ex.row.programSlots);
    final program = ref.watch(programProvider).value;
    final slot = slots.isEmpty || program == null ? null : program.slot(slots.first);
    final freeze = ref.watch(activeFreezesProvider)[ex.row.exerciseId];
    final lines = <String>[
      if (sug != null) sug.headline,
      ...?sug?.why,
      if (slot != null && slot.notes.isNotEmpty) 'Program: ${slot.notes}',
      if (freeze != null) 'Progression frozen: ${freeze.reason}',
      if (ex.row.notes.isNotEmpty) 'Notes: ${ex.row.notes}',
    ];
    // The suggestion's chain reads as labelled steps: Base → Rule → Readiness / Recovery / Nutrition → Weight.
    final style = AppType.bodyS.copyWith(fontSize: 13, color: AppColors.textSecondary);
    return Padding(
      key: ValueKey('why-${ex.row.id}'),
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: switch (RegExp(r'^(Base|Rule|Band|Sets|Equipment|Overshoot|Option|Ready|Target|Drop set|Readiness|Recovery|Nutrition|Weight|Form reset\?)(?::\s?|\s)').firstMatch(l)) {
              final m? => Text.rich(TextSpan(children: [
                  TextSpan(text: '${m.group(1)}  ', style: style.copyWith(fontWeight: FontWeight.w800, color: AppColors.accent)),
                  TextSpan(text: l.substring(m.end)),
                ]), style: style),
              null => Text('• $l', style: style),
            },
          ),
      ]),
    );
  }

  double get _increment => ref.read(currentSettingsProvider).increments.of(widget.info?.equipmentKind ?? EquipmentKind.other);

  /// The working set a follow-up hangs under ([s] itself when it's a working set).
  WorkoutSet _parentOf(WorkoutSet s) {
    final i = ex.sets.indexWhere((x) => x.id == s.id);
    for (var j = i; j >= 0; j--) {
      if (!ex.sets[j].isFollowUp) return ex.sets[j];
    }
    return s;
  }

  Future<void> _addFollowUp(WorkoutSet s, SetKind kind, {String? technique}) => ref.read(sessionRepositoryProvider).addFollowUp(
        ex,
        _parentOf(s),
        kind,
        increment: _increment,
        grid: ref.read(exerciseGridProvider(ex.row.exerciseId)),
        technique: technique ?? (kind == SetKind.drop ? s.technique : null),
      );

  Future<void> _setMenu(WorkoutSet s) async {
    final techniques = ref.read(programProvider).value?.techniques ?? const {};
    final canFollow = !s.isWarmup;
    final picked = await showAppSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 16), children: [
          const ListTile(dense: true, title: Text('SET TYPE', style: TextStyle(fontSize: 12, color: AppColors.textTertiary))),
          ListTile(key: const ValueKey('kind-working'), title: const Text('Working set'), onTap: () => Navigator.of(ctx).pop('working')),
          ListTile(key: const ValueKey('kind-warmup'), leading: const _KindLetter(SetKind.warmup), title: const Text('Warm-up'), onTap: () => Navigator.of(ctx).pop('warmup')),
          ListTile(
            key: const ValueKey('kind-drop'),
            leading: const _KindLetter(SetKind.drop),
            title: const Text('Drop set'),
            subtitle: const Text('Lighter, to failure, no rest. Volume only, not e1RM or ranks'),
            onTap: () => Navigator.of(ctx).pop('drop'),
          ),
          ListTile(
            key: const ValueKey('kind-myo'),
            leading: const _KindLetter(SetKind.myo),
            title: const Text('Myo-rep cycle'),
            subtitle: const Text('Same load: rest 5 s, 2 reps. Repeat until you miss'),
            onTap: () => Navigator.of(ctx).pop('myo'),
          ),
          ListTile(
            key: const ValueKey('kind-hold'),
            leading: const _KindLetter(SetKind.hold),
            title: const Text('Weighted static hold'),
            subtitle: const Text('Hold the stretched position; REPS is seconds'),
            onTap: () => Navigator.of(ctx).pop('hold'),
          ),
          if (canFollow) ...[
            const Divider(),
            const ListTile(dense: true, title: Text('ADD UNDER THIS SET', style: TextStyle(fontSize: 12, color: AppColors.textTertiary))),
            ListTile(
              key: const ValueKey('follow-drop'),
              leading: const Icon(Icons.south_rounded, color: AppColors.xp),
              title: const Text('Add drop set'),
              subtitle: const Text('Pre-filled 20–25 % lighter'),
              onTap: () => Navigator.of(ctx).pop('follow:drop'),
            ),
            ListTile(
              key: const ValueKey('follow-myo'),
              leading: const Icon(Icons.replay_rounded, color: AppColors.accent),
              title: const Text('Add myo-rep cycle'),
              onTap: () => Navigator.of(ctx).pop('follow:myo'),
            ),
            ListTile(
              key: const ValueKey('follow-hold'),
              leading: const Icon(Icons.pause_circle_outline_rounded, color: AppColors.hold),
              title: const Text('Add 30 s static hold'),
              onTap: () => Navigator.of(ctx).pop('follow:hold'),
            ),
          ],
          if (!s.isWarmup && s.kind != SetKind.hold)
            SwitchListTile(
              key: const ValueKey('toggle-partials'),
              secondary: const Text('+P', style: TextStyle(fontWeight: FontWeight.w800)),
              title: const Text('+ partials'),
              subtitle: const Text('Partial reps after the last full rep (reps stay full reps)'),
              value: s.partials,
              onChanged: (v) => Navigator.of(ctx).pop(v ? 'partials:on' : 'partials:off'),
            ),
          if (techniques.isNotEmpty && s.isWorkingSet) ...[
            const Divider(),
            const ListTile(dense: true, title: Text('PROGRAM TECHNIQUE ON THIS SET', style: TextStyle(fontSize: 12, color: AppColors.textTertiary))),
            for (final t in techniques.values)
              ListTile(
                key: ValueKey('technique-${t.id}'),
                leading: Text(techniqueTag(t.id)),
                title: Text(t.name),
                onTap: () => Navigator.of(ctx).pop('technique:${t.id}'),
              ),
          ],
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
            title: const Text('Delete set', style: TextStyle(color: AppColors.danger)),
            onTap: () => Navigator.of(ctx).pop('delete'),
          ),
        ]),
      ),
    );
    if (picked == null) return;
    final repo = ref.read(sessionRepositoryProvider);
    if (picked == 'delete') return mounted ? deleteSetWithUndo(context, ref, ctx, s) : null;
    if (picked.startsWith('follow:')) return _addFollowUp(s, SetKind.fromId(picked.substring(7)));
    if (picked.startsWith('partials:')) return repo.setPartials(s.id, picked == 'partials:on');
    await repo.setSetKind(s, kind: picked);
    if (picked.startsWith('technique:')) {
      // The technique's follow-ups (two 25 % drops, a myo cycle, a 30 s hold) appear under the set.
      final id = picked.substring('technique:'.length);
      final i = ex.sets.indexWhere((x) => x.id == s.id);
      final hasFollowUps = i + 1 < ex.sets.length && ex.sets[i + 1].isFollowUp;
      if (!hasFollowUps) {
        for (final k in followUpsFor(id)) {
          await repo.addFollowUp(ex, s, k, increment: _increment, grid: ref.read(exerciseGridProvider(ex.row.exerciseId)), technique: id);
        }
      }
    }
  }
}

/// The pinned header of one exercise: card colored with rounded top corners; a hairline appears once sets scroll under it.
class _PinnedHeader extends SliverPersistentHeaderDelegate {
  _PinnedHeader({required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.card)),
        border: Border(bottom: BorderSide(color: overlapsContent ? t.hairline : Colors.transparent, width: 0.5)),
      ),
      child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.card)), child: child),
    );
  }

  @override
  bool shouldRebuild(_PinnedHeader old) => true;
}

/// The letter of a set type, in its color.
class _KindLetter extends StatelessWidget {
  const _KindLetter(this.kind);
  final SetKind kind;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 24,
        child: Text(kind.letter,
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w800, color: kindColor(kind))),
      );
}

Color kindColor(SetKind k) => switch (k) {
      SetKind.warmup => AppColors.warning,
      SetKind.drop => AppColors.xp,
      SetKind.myo => AppColors.accent,
      SetKind.hold => AppColors.hold,
      SetKind.working => AppColors.textPrimary,
    };

/// "+ DROP" / "+ CYCLE" under the last completed drop or myo cycle.
class _MoreFollowUp extends StatelessWidget {
  const _MoreFollowUp({required this.buttonKey, required this.kind, required this.onTap});
  final Key buttonKey;
  final SetKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: buttonKey,
            style: TextButton.styleFrom(foregroundColor: kindColor(kind), visualDensity: VisualDensity.compact),
            onPressed: onTap,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text(kind == SetKind.drop ? 'ANOTHER DROP' : 'ANOTHER CYCLE', style: const TextStyle(fontSize: 12)),
          ),
        ),
      );
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final style = AppType.label.copyWith(fontSize: 10, color: AppColors.textTertiary);
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 2),
      child: Row(children: [
        SizedBox(width: 40, child: Text('SET', style: style)),
        Expanded(flex: 4, child: Text('PREV', style: style)),
        Expanded(flex: 3, child: Center(child: Text('KG', style: style))),
        Expanded(flex: 3, child: Center(child: Text('REPS', style: style))),
        SizedBox(width: 46, child: Center(child: Text('EFFORT', style: style))),
        const SizedBox(width: 44),
      ]),
    );
  }
}

class _MutedLine extends StatelessWidget {
  const _MutedLine({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(text, style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textTertiary)),
        ),
      );
}

/// Between two sets: the rest actually taken before the second one, e.g. "⏱ 2:14".
class _RestMarker extends StatelessWidget {
  const _RestMarker({required this.set});
  final WorkoutSet set;

  @override
  Widget build(BuildContext context) {
    final t = Duration(seconds: set.restSeconds ?? 0);
    return FadeUp(
      dy: 0,
      child: Padding(
      key: ValueKey('rest-marker-${set.id}'),
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(children: [
        const Expanded(child: Divider(height: 1, color: AppColors.outline)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.timer_outlined, size: 13, color: AppColors.textTertiary),
            const SizedBox(width: 3),
            Text(formatClock(t), style: AppType.bodyS.copyWith(fontSize: 11, color: AppColors.textTertiary, fontFeatures: AppType.tabular)),
          ]),
        ),
        const Expanded(child: Divider(height: 1, color: AppColors.outline)),
      ]),
      ),
    );
  }
}

/// The ⓘ on a target that changed during the workout: what it was and why it moved.
void _explainAdjustment(BuildContext context, WorkoutSet s) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: ValueKey('adjusted-dialog-${s.id}'),
        title: const Text('Target changed'),
        content: Text(
          (s.adjustReason ?? '').startsWith('Weight steps updated')
              ? '${s.adjustReason}\n\nChanging an exercise\'s weight steps is the one thing that re-plans a running workout: only the sets you have not done yet move, '
                  'and the ones you logged stay as they are.'
              : '${s.adjustReason}\n\nOnly later sets of the same exercise change, and only from how your earlier sets went. '
                  'The rest of today\'s plan stays as it was when you started.',
        ),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
      ),
    );

/// One compact set row.
class _SetRow extends ConsumerWidget {
  const _SetRow({
    super.key,
    required this.set,
    this.above,
    required this.number,
    required this.higherRep,
    required this.prev,
    required this.exerciseRir,
    required this.assisted,
    required this.ctx,
    required this.onSetMenu,
    this.repsHint,
    this.plate,
  });

  /// The range or band ("18–22"), small inside the REPS cell; "aim 8+" on a suggested drop.
  final String? repsHint;

  /// The plates for this set (active set of plate-loaded equipment only): a chip that opens the plate sheet.
  final PlatePlan? plate;

  final WorkoutSet set;

  /// The row above (a drop shows its % under that).
  final WorkoutSet? above;
  final int? number;
  final RepRange? higherRep;
  final LoggedSet? prev;
  final int exerciseRir;
  final bool assisted;
  final BlockContext ctx;
  final VoidCallback onSetMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = set;
    final kind = s.kind;
    final follow = kind.isFollowUp;
    final repo = ref.read(sessionRepositoryProvider);
    final overridePct = !s.isWarmup && !follow && s.suggestedWeight != null && s.suggestedWeight! > 0 && repo.wouldOverride(s, s.weight)
        ? ((s.weight - s.suggestedWeight!) / s.suggestedWeight! * 100).round()
        : null;
    final effort = s.isWarmup || kind == SetKind.hold ? null : (Effort.fromRpe(s.rpe) ?? Effort.fromRir(s.targetRir ?? exerciseRir));
    final label = kind == SetKind.working ? '${number ?? ''}' : kind.letter;
    final from = above?.weight;
    final sub = switch (kind) {
      SetKind.drop => from != null && from > 0 && s.weight < from ? '−${((from - s.weight) / from * 100).round()}%' : null,
      SetKind.myo => '${myoRestSeconds}s',
      SetKind.hold => 'HOLD',
      _ => s.technique != null ? techniqueTag(s.technique!) : (higherRep != null ? '×$higherRep' : null),
    };
    final t = context.tokens;
    final done = s.completed;
    final warm = s.isWarmup;
    final active = ctx.activeSetId == s.id && !done;
    final upNext = ctx.upNextSetId == s.id && !done;
    // Sizes: the active set gets larger inputs, warm-ups are compact.
    final cellH = active ? 48.0 : (warm ? 32.0 : 38.0);
    final fontSize = active ? 21.0 : (warm ? 14.0 : 17.0);
    final bg = done ? t.mint.withValues(alpha: 0.10) : (active ? t.raised : Colors.transparent);
    // Upcoming sets are dimmed; the active set, done sets and the one being typed into are not.
    final dim = !done && !active && ctx.focused?.setId != s.id;
    // A suggested drop stays dimmed until it is ticked (accepted); ignoring it costs nothing.
    final suggested = s.technique == suggestedDropTechnique && !done;

    Widget cell(KeypadField f) {
      final target = KeypadTarget(s.id, f);
      final focused = ctx.focused == target;
      final value = f == KeypadField.kg ? loadText(s.weight) : (kind == SetKind.hold ? '${s.reps}s' : '${s.reps}');
      final entered = s.completed ||
          ctx.edited.contains(target) ||
          (f == KeypadField.kg ? (s.suggestedWeight != null && s.weight != s.suggestedWeight) : (s.suggestedReps != null && s.reps != s.suggestedReps));
      final buffer = focused ? ctx.buffer : null;
      final text = buffer != null && !buffer.isEmpty ? buffer.text : value;
      // The coach's suggestion shows as a placeholder (grey) until it is changed or the set is done.
      final grey = buffer == null || buffer.isEmpty ? !entered : false;
      final good = s.completed && overridePct != null && loggedSetFromRow(s, rir: exerciseRir).isGoodOverride;
      final amber = f == KeypadField.kg && overridePct != null && !good;
      return Expanded(
        flex: 3,
        child: GestureDetector(
          key: ctx.cellKey(target),
          behavior: HitTestBehavior.opaque,
          onTap: s.completed ? null : () => ctx.onFocus(target),
          child: AnimatedContainer(
            key: ValueKey('cell-${f.name}-${s.id}'),
            duration: motion(context, Motion.fast),
            height: cellH,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: focused ? t.track : (done ? Colors.transparent : (active ? t.track : t.raised)),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: focused ? t.mint : (amber ? AppColors.warning : Colors.transparent), width: focused ? 1.5 : 1),
            ),
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              // Each keystroke lands with a small bump.
              Bump(
                trigger: focused ? text : null,
                scale: 1.08,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(
                      text,
                      maxLines: 1,
                      softWrap: false,
                      style: AppType.number.copyWith(fontSize: fontSize, fontWeight: FontWeight.w700, color: grey ? t.textSecondary : t.text),
                    ),
                    if (f == KeypadField.reps && repsHint != null && !done)
                      Text(repsHint!,
                          key: ValueKey('reps-hint-${s.id}'),
                          maxLines: 1,
                          softWrap: false,
                          style: AppType.label.copyWith(fontSize: 10, height: 1.1, letterSpacing: 0, color: t.textSecondary, fontFeatures: AppType.tabular)),
                  ]),
                ),
              ),
              if (good && f == KeypadField.kg)
                Positioned(
                  right: -4,
                  top: -9,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(6)),
                    child: Text('+$overridePct%', key: ValueKey('good-override-${s.id}'), style: AppType.label.copyWith(fontSize: 9, color: AppColors.onPrimary, letterSpacing: 0)),
                  ),
                ),
              if (amber)
                Positioned(
                  right: -4,
                  top: -9,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: AppColors.warning, borderRadius: BorderRadius.circular(6)),
                    child: Text('+$overridePct%', key: ValueKey('override-${s.id}'), style: AppType.label.copyWith(fontSize: 9, color: AppColors.onPrimary, letterSpacing: 0)),
                  ),
                ),
            ]),
          ),
        ),
      );
    }

    final labelColor = done ? t.mint : kindColor(kind);
    return SwipeSetRow(
      id: s.id,
      onDelete: () => deleteSetWithUndo(context, ref, ctx, s),
      onSwipeRight: s.completed ? null : () => ctx.onComplete(s),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // While resting: the next set says so.
        if (upNext)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 0, 0),
            child: Text('UP NEXT', key: ValueKey('up-next-${s.id}'), style: AppType.label.copyWith(fontSize: 10, color: t.mint)),
          ),
        if (s.technique == suggestedDropTechnique)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 0, 0),
            child: Text('SUGGESTED DROP', key: ValueKey('suggested-drop-${s.id}'), style: AppType.label.copyWith(fontSize: 10, color: kindColor(kind))),
          ),
        AnimatedOpacity(
          duration: motion(context, Motion.fast),
          opacity: suggested ? 0.5 : (dim ? (warm ? 0.5 : 0.7) : 1),
          // Ticked: one pass of light sweeps across the row while it turns mint.
          child: Shine(
            playOnBuild: false,
            trigger: done ? true : null,
            radius: 12,
            strength: 0.14,
            child: AnimatedContainer(
            duration: motion(context, Motion.medium),
            curve: Motion.enter,
            margin: const EdgeInsets.symmetric(vertical: 2),
            padding: EdgeInsets.only(left: follow ? 10 : 0),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              // Follow-ups hang under their set: a colored rail on the left.
              border: follow ? Border(left: BorderSide(color: kindColor(kind), width: 3)) : null,
            ),
            child: Stack(children: [
              // The active set: a mint accent on the left edge.
              Positioned(
                left: 0,
                top: 6,
                bottom: 6,
                child: AnimatedContainer(
                  key: ValueKey('active-accent-${s.id}'),
                  duration: motion(context, Motion.fast),
                  width: active ? 3 : 0,
                  decoration: BoxDecoration(color: t.mint, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Row(children: [
                Stack(clipBehavior: Clip.none, children: [
                  InkWell(
                    key: ValueKey('set-label-${s.id}'),
                    onTap: s.completed ? null : onSetMenu,
                    child: SizedBox(
                      width: follow ? 30 : 40,
                      height: cellH < 40 ? 40 : cellH,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(label, style: AppType.number.copyWith(fontSize: warm ? 14 : 17, fontWeight: FontWeight.w700, color: labelColor)),
                        if (sub != null) Text(sub, maxLines: 1, style: AppType.label.copyWith(fontSize: 9, color: follow ? kindColor(kind) : AppColors.xp, letterSpacing: 0)),
                      ]),
                    ),
                  ),
                  // The target changed: a dot on the set number (never on the KG / REPS cells, which stay fully tappable).
                  if (s.adjustReason != null)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: GestureDetector(
                        key: ValueKey('adjusted-${s.id}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _explainAdjustment(context, s),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: Center(child: SizedBox(width: 8, height: 8, child: DecoratedBox(decoration: BoxDecoration(color: t.mint, shape: BoxShape.circle)))),
                        ),
                      ),
                    ),
                ]),
                Expanded(
                  flex: 4,
                  child: InkWell(
                    key: ValueKey('prev-${s.id}'),
                    onTap: prev == null || s.completed ? null : () => _copyPrev(ref),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        prev == null ? '—' : '${prev!.weight < 0 ? formatKg(prev!.weight) : loadText(prev!.weight)} × ${prev!.reps}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.bodyS.copyWith(fontSize: warm ? 12 : 13, color: t.textSecondary, fontFeatures: AppType.tabular),
                      ),
                    ),
                  ),
                ),
                cell(KeypadField.kg),
                cell(KeypadField.reps),
                SizedBox(
                  width: 46,
                  child: Center(
                    child: effort == null
                        ? Text('—', style: TextStyle(color: t.textTertiary))
                        : _EffortBadge(
                            key: ValueKey('effort-${s.id}'),
                            setId: s.id,
                            effort: effort,
                            partials: s.partials,
                            onTap: s.completed ? null : () => repo.updateSet(s.id, rpe: () => effort.next.rpe),
                            // Long-press: "+ partials" (also in the SET menu).
                            onLongPress: () => repo.setPartials(s.id, !s.partials),
                          ),
                  ),
                ),
                _CheckButton(done: done, warm: warm, onTap: () => ctx.onComplete(s)),
              ]),
              // The active set of plate-loaded equipment: the plates to move, under its KG cell.
              if (plate != null)
                Padding(
                  padding: EdgeInsets.only(top: (cellH < 40 ? 40 : cellH) + 2, left: follow ? 30 : 44, bottom: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PlateChip(
                      key: ValueKey('plate-chip-${s.id}'),
                      plan: plate!,
                      onTap: () => showPlateSheet(context, plate!, setLabel: s.isWarmup ? 'warm-up' : (number == null ? null : 'set $number')),
                    ),
                  ),
                ),
            ]),
          ),
          ),
        ),
      ]),
    );
  }

  Future<void> _copyPrev(WidgetRef ref) => ctx.onCopyPrev(set, prev!);
}

/// The effort of a set as a badge (F / 1 / 2 / 3+), one color per level: failure red, one left orange, two left yellow, three or more grey.
class _EffortBadge extends StatelessWidget {
  const _EffortBadge({super.key, required this.setId, required this.effort, required this.partials, required this.onTap, required this.onLongPress});
  final int setId;
  final Effort effort;
  final bool partials;
  final VoidCallback? onTap;
  final VoidCallback onLongPress;

  static Color colorOf(Effort e) => switch (e) {
        Effort.failure => AppColors.danger,
        Effort.oneLeft => AppColors.streak,
        Effort.twoLeft => AppColors.warning,
        Effort.threePlus => AppColors.textSecondary,
      };

  @override
  Widget build(BuildContext context) {
    final c = colorOf(effort);
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      haptic: true,
      semanticLabel: 'Effort ${effort.label}${partials ? ' with partials' : ''}',
      child: SizedBox(
        width: 46,
        height: 44,
        child: Center(
          child: AnimatedContainer(
            duration: motion(context, Motion.fast),
            width: 40,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(9)),
            child: Bump(
              trigger: '${effort.label}$partials',
              scale: 1.2,
              child: Text(partials ? '${effort.label}+P' : effort.label,
                  key: ValueKey('effort-label-$setId'),
                  maxLines: 1,
                  style: AppType.number.copyWith(fontSize: partials ? 11 : 15, fontWeight: FontWeight.w700, color: c)),
            ),
          ),
        ),
      ),
    );
  }
}

/// The set's check: an outlined circle that fills mint with a check popping in when the set is done.
class _CheckButton extends StatelessWidget {
  const _CheckButton({required this.done, required this.warm, required this.onTap});
  final bool done;
  final bool warm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final d = warm ? 26.0 : 32.0;
    return Tooltip(
      message: done ? 'Mark not done' : 'Complete set',
      child: Pressable(
        onTap: onTap,
        // The haptic belongs to the set being logged (the screen gives it, also for a swipe), not to the press.
        scale: 0.88,
        child: SizedBox(
          width: 48,
          height: 44,
          child: Center(
            // Done: the circle fills, the check pops in on the spring and a small burst leaves the button.
            child: Burst(
              trigger: done ? true : null,
              radius: warm ? 20 : 26,
              sparks: warm ? 6 : 8,
              child: AnimatedContainer(
              duration: motion(context, Motion.fast),
              curve: Motion.enter,
              width: d,
              height: d,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? t.mint : Colors.transparent,
                border: Border.all(color: done ? t.mint : t.textTertiary, width: 2),
              ),
              child: AnimatedScale(
                scale: done ? 1 : 0,
                duration: motion(context, done ? Motion.springDuration : Motion.fast),
                curve: done ? Motion.springSoft : Motion.exit,
                child: Icon(Icons.check_rounded, size: d * 0.66, color: t.onMint),
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Deletes a set (swipe or the set menu) and offers Undo for 3 s. A typed value is committed first, so
/// Undo brings back exactly what was on screen.
Future<void> deleteSetWithUndo(BuildContext context, WidgetRef ref, BlockContext ctx, WorkoutSet s) async {
  final messenger = ScaffoldMessenger.of(context);
  await ctx.onCommit();
  final repo = ref.read(sessionRepositoryProvider);
  final gone = await repo.workoutSet(s.id) ?? s;
  await repo.deleteSet(gone);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      key: const ValueKey('set-deleted-snackbar'),
      content: const Text('Set deleted'),
      duration: const Duration(seconds: 3),
      persist: false,
      dismissDirection: DismissDirection.horizontal,
      action: SnackBarAction(label: 'Undo', onPressed: () => repo.restoreSet(gone)),
    ));
}
