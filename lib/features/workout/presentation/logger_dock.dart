import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/training.dart';
import '../../../core/domain/units.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../data/session_repository.dart';
import '../domain/set_kinds.dart';
import 'keypad.dart';
import 'plate_sheet.dart';
import 'rest_flight.dart';
import 'rest_timer.dart';

/// The set to do now, in the thumb's reach: what to load and how many, readable from the floor, and one button to log it. While resting
/// the time takes the first line; the next set stays under it. The table above holds everything else.
class LoggerDock extends ConsumerStatefulWidget {
  const LoggerDock({
    super.key,
    required this.exercise,
    required this.name,
    required this.set,
    required this.prev,
    required this.plate,
    required this.endsAt,
    required this.restTotal,
    required this.allDone,
    required this.ringKey,
    required this.onLog,
    required this.onEdit,
    required this.onCopyPrev,
    required this.onFinish,
    this.finishing = false,
  });

  final ActiveExercise? exercise;
  final String name;

  /// Null: nothing left to do.
  final WorkoutSet? set;
  final LoggedSet? prev;
  final PlatePlan? plate;

  /// The running rest, or null.
  final DateTime? endsAt;
  final int? restTotal;
  final bool allDone;

  /// Where the ring of the set just ticked lands.
  final GlobalKey ringKey;
  final ValueChanged<WorkoutSet> onLog;
  final ValueChanged<KeypadTarget> onEdit;
  final void Function(WorkoutSet set, LoggedSet prev) onCopyPrev;
  final VoidCallback onFinish;
  final bool finishing;

  @override
  ConsumerState<LoggerDock> createState() => _LoggerDockState();
}

class _LoggerDockState extends ConsumerState<LoggerDock> {
  Timer? _tick;

  /// A second tap right after the first must neither undo the set nor log the next one.
  final _sinceLog = Stopwatch();
  int? _sent;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(LoggerDock old) {
    super.didUpdateWidget(old);
    if (old.endsAt != widget.endsAt) _sync();
  }

  void _sync() {
    if (widget.endsAt == null) {
      _tick?.cancel();
      _tick = null;
    } else {
      _tick ??= Timer.periodic(const Duration(milliseconds: 250), (_) => mounted ? setState(() {}) : null);
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _log(WorkoutSet s) {
    if (_sinceLog.isRunning && _sinceLog.elapsedMilliseconds < (_sent == s.id ? 1500 : 450)) return;
    _sinceLog
      ..reset()
      ..start();
    _sent = s.id;
    widget.onLog(s);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = widget.set;
    final remaining = widget.endsAt?.difference(ref.watch(clockProvider)());
    final resting = remaining != null && remaining.inMilliseconds > 0;
    return DecoratedBox(
      key: const ValueKey('logger-dock'),
      decoration: BoxDecoration(color: t.card, borderRadius: const BorderRadius.vertical(top: Radius.circular(24)), border: Border(top: BorderSide(color: t.hairline))),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: EdgeInsets.fromLTRB(t.screenMargin, 14, t.screenMargin, 0),
          // The big figures are already as large as they need to be; sentences follow the system up to where the dock would eat the list.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: SmoothSize(
              child: s == null || widget.allDone ? _done(t) : _set(t, s, resting ? remaining : null),
            ),
          ),
        ),
      ),
    );
  }

  Widget _done(SpotterTokens t) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Every set done', style: AppType.titleL.copyWith(color: t.text)),
        const SizedBox(height: 14),
        SButton(key: const ValueKey('dock-finish'), label: 'Finish workout', busy: widget.finishing, onPressed: widget.onFinish),
      ]);

  Widget _set(SpotterTokens t, WorkoutSet s, Duration? rest) {
    final hold = s.kind == SetKind.hold;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Swap(
        id: rest != null,
        child: rest != null ? _rest(t, rest) : _title(t, s),
      ),
      const SizedBox(height: 4),
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              _figure(t, s, KeypadField.kg, s.weight == 0 ? 'BW' : formatKg(s.weight), s.weight == 0 ? '' : unitLabel),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('×', style: AppType.titleL.copyWith(color: t.textTertiary))),
              _figure(t, s, KeypadField.reps, '${s.reps}', hold ? 'sec' : 'reps'),
            ]),
          ),
        ),
        if (widget.plate != null) ...[
          const SizedBox(width: 12),
          PlateDock(key: ValueKey('plate-chip-${s.id}'), plan: widget.plate!, onTap: () => showPlateSheet(context, widget.plate!, setLabel: _which(s).toLowerCase())),
        ],
      ]),
      const SizedBox(height: 10),
      SButton(
        key: const ValueKey('dock-log'),
        label: s.isWarmup ? 'Log warm-up' : 'Log set',
        variant: rest == null ? SButtonVariant.primary : SButtonVariant.secondary,
        // The haptic belongs to the set being logged.
        haptic: false,
        onPressed: () => _log(s),
      ),
    ]);
  }

  /// "Set 2 of 3".
  String _which(WorkoutSet s) {
    if (s.kind.isFollowUp) return switch (s.kind) { SetKind.drop => 'Drop set', SetKind.myo => 'Myo-reps', _ => 'Hold' };
    final same = [for (final x in widget.exercise!.sets) if (x.kind == s.kind) x.id];
    return '${s.isWarmup ? 'Warm-up' : 'Set'} ${same.indexOf(s.id) + 1} of ${same.length}';
  }

  Widget _title(SpotterTokens t, WorkoutSet s) {
    final ex = widget.exercise!;
    final lo = s.targetRepMin ?? ex.row.repMin, hi = s.targetRepMax ?? ex.row.repMax;
    final prev = widget.prev;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(color: t.text)),
          const SizedBox(height: 2),
          Text(
            s.isWorkingSet ? '${_which(s)}, ${lo == hi ? lo : '$lo–$hi'} reps' : _which(s),
            style: AppType.bodyS.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular),
          ),
        ]),
      ),
      if (prev != null)
        Pressable(
          key: const ValueKey('dock-prev'),
          onTap: () => widget.onCopyPrev(s, prev),
          semanticLabel: 'Last time ${formatKg(prev.weight)} $unitLabel times ${prev.reps}. Use these numbers.',
          child: Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('Last time', style: AppType.bodyS.copyWith(color: t.textSecondary)),
              const SizedBox(height: 2),
              Text('${prev.weight == 0 ? 'BW' : formatKg(prev.weight)} × ${prev.reps}', style: AppType.title.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular)),
            ]),
          ),
        ),
    ]);
  }

  Widget _rest(SpotterTokens t, Duration left) {
    final timer = ref.read(restTimerProvider);
    final total = (widget.restTotal ?? 1).clamp(1, 3600);
    Widget small(String label, String spoken, VoidCallback onTap, {Key? k}) => Pressable(
          key: k,
          onTap: onTap,
          haptic: true,
          semanticLabel: spoken,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(Radii.control)),
            child: Text(label, style: AppType.title.copyWith(fontSize: 15, color: t.text)),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        ValueListenableBuilder<bool>(
          valueListenable: RestFlight.flying,
          builder: (_, flying, child) => Opacity(opacity: flying ? 0 : 1, child: child),
          child: SRing(key: widget.ringKey, value: (left.inMilliseconds / (total * 1000)).clamp(0.0, 1.0), size: 34, stroke: 5, color: t.mint, track: t.track, animate: false),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(formatClock(left), key: const ValueKey('dock-rest'), semanticsLabel: 'Rest, ${formatClock(left)} left', style: AppType.displayL.copyWith(color: t.mint)),
          ),
        ),
        small('−15', '15 seconds less', () => timer.adjust(-15), k: const ValueKey('rest-minus')),
        const SizedBox(width: 8),
        small('+15', '15 seconds more', () => timer.adjust(15), k: const ValueKey('rest-plus')),
        const SizedBox(width: 8),
        small('Skip', 'Skip the rest', timer.skip, k: const ValueKey('rest-skip')),
      ]),
      const SizedBox(height: 6),
      Text('Next: ${widget.name}, ${_which(widget.set!).toLowerCase()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(color: t.textSecondary)),
    ]);
  }

  Widget _figure(SpotterTokens t, WorkoutSet s, KeypadField f, String value, String unit) => Pressable(
        key: ValueKey('dock-${f.name}'),
        onTap: () => widget.onEdit(KeypadTarget(s.id, f)),
        haptic: true,
        semanticLabel: '${f == KeypadField.kg ? 'Weight' : 'Repetitions'}, $value $unit. Change.',
        child: ExcludeSemantics(
          child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            RollingText(value, style: AppType.displayXL.copyWith(fontSize: 68, height: 1.05, color: t.text)),
            if (unit.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 4), child: Text(unit, style: AppType.title.copyWith(fontSize: 18, color: t.textSecondary))),
          ]),
        ),
      );
}
