import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_message_provider.dart';
import '../../gamification/domain/achievements.dart' show AchievementDef;
import '../data/cardio_rewards.dart';
import 'engine_rank_up_screen.dart';
import '../data/cardio_session_repository.dart';
import '../domain/adaptation.dart';
import '../domain/session_results.dart';
import '../domain/session_text.dart';

/// After a session: the results in plain words, a one-tap rating, and what happens next (the adaptation, with its reason).
class CardioResultScreen extends ConsumerStatefulWidget {
  const CardioResultScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<CardioResultScreen> createState() => _CardioResultScreenState();
}

class _CardioResultScreenState extends ConsumerState<CardioResultScreen> {
  CardioRecord? _record;
  var _loaded = false;
  SessionRating? _msgRating;
  String? _msg;
  RewardsOutcome? _rewards;
  var _rewarding = false;

  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(finishedCardioRecordsProvider).value;
    if (rows != null) _record = rows.where((r) => r.row.id == widget.id).firstOrNull ?? _record;
    final r = _record;
    if (r == null) {
      if (!_loaded) {
        _loaded = true;
        ref.read(cardioSessionRepositoryProvider).byId(widget.id).then((x) {
          if (mounted && x != null) setState(() => _record = x);
        });
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // XP, new achievements and the Engine rank-up are settled once the session is on screen.
    if (!_rewarding) {
      _rewarding = true;
      final rewards = ref.read(cardioRewardsProvider);
      final router = GoRouter.of(context);
      final pending = ref.read(pendingEngineRankUpProvider.notifier);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final out = await rewards.process(widget.id);
        if (!mounted) return;
        setState(() => _rewards = out);
        if (out.rankUp != null) {
          pending.set(out.rankUp);
          router.push(Routes.cardioRankUp);
        }
      });
    }
    final row = r.row;
    final finished = ref.watch(finishedCardioProvider);
    final decision = decideAfterSession(finished);
    final rated = r.rating != null;
    final messages = ref.watch(cardioMessagesProvider);
    // One message per rating: picked once, so it does not change on every rebuild.
    if (rated && _msgRating != r.rating) {
      _msgRating = r.rating;
      _msg = messages.forResult(decision, row, r);
    }
    String n(double? v, [int d = 0]) => v == null ? '–' : v.toStringAsFixed(d);

    return Scaffold(
      appBar: AppBar(title: Text(r.planned.isGoalEvent ? 'Goal event' : 'Session done'), automaticallyImplyLeading: false),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              if (r.planned.isGoalEvent) ...[
                _GoalCelebration(record: r),
                const SizedBox(height: 12),
              ],
              Text(sessionTitle(r.planned), key: const ValueKey('result-title'), style: AppType.titleL),
              const SizedBox(height: 12),
              GameCard(
                key: const ValueKey('result-stats'),
                child: Wrap(spacing: 24, runSpacing: 12, children: [
                  _Stat('Done', '${n(row.completionPct)}%'),
                  _Stat('In range', row.timeInZonePct == null ? '–' : '${n(row.timeInZonePct)}%', key: const ValueKey('result-in-zone')),
                  _Stat('Average', row.avgHr == null ? '–' : '${n(row.avgHr)} bpm'),
                  _Stat('Highest', row.maxHr == null ? '–' : '${n(row.maxHr)} bpm'),
                  if (row.hrDriftPct != null) _Stat('Heart-rate drift', '${n(row.hrDriftPct, 1)}%'),
                  if (row.hrRecovery1m != null) _Stat('1-min recovery', '${n(row.hrRecovery1m)} bpm'),
                ]),
              ),
              if (row.avgHr == null)
                const Padding(padding: EdgeInsets.only(top: 8), child: Text('No heart rate was recorded. Wear your Watch (or a heart-rate monitor) next time for in-range results.', style: TextStyle(color: AppColors.textSecondary, fontSize: 13))),
              if ((_rewards?.xp ?? row.xpEarned) > 0 || (_rewards?.achievements.isNotEmpty ?? false)) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if ((_rewards?.xp ?? row.xpEarned) > 0) Chip(key: const ValueKey('result-xp'), avatar: const Icon(Icons.bolt_rounded, size: 18, color: AppColors.xp), label: Text('+${_rewards?.xp ?? row.xpEarned} XP')),
                  for (final a in _rewards?.achievements ?? const <AchievementDef>[]) Chip(key: ValueKey('result-ach-${a.key}'), avatar: const Icon(Icons.military_tech_rounded, size: 18), label: Text(a.title)),
                ]),
              ],
              const SectionHeader('How did it feel?'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final rating in SessionRating.values)
                  ChoiceChip(
                    key: ValueKey('rate-${rating.name}'),
                    label: Text(rating.label),
                    selected: r.rating == rating,
                    onSelected: (_) => ref.read(cardioSessionRepositoryProvider).setRating(widget.id, rating),
                  ),
              ]),
              if (rated) ...[
                const SectionHeader('What happens next'),
                GameCard(
                  key: const ValueKey('result-adaptation'),
                  accent: AppColors.warning,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_msg ?? decision.reason, key: const ValueKey('result-message'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 6),
                    Text(decision.reason, key: const ValueKey('result-reason'), style: const TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    Text('${decision.action.label}${decision.ladderDelta == 0 ? '' : decision.ladderDelta > 0 ? ' (+1 step)' : ' (−1 step)'}', key: const ValueKey('result-action'), style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
                  ]),
                ),
              ],
              const SizedBox(height: 8),
              Text('Load ${math.max(0, (row.load ?? 0)).round()} · ${row.source == 'watch' ? 'Apple Watch' : 'phone'}', style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(width: double.infinity, child: FilledButton(key: const ValueKey('result-done'), onPressed: () => context.go(Routes.cardio), child: Text(rated ? 'Done' : 'Skip rating'))),
          ),
        ]),
      ),
    );
  }
}

/// The goal event (the 5K, the 10K…) is its own moment.
class _GoalCelebration extends StatelessWidget {
  const _GoalCelebration({required this.record});
  final CardioRecord record;

  @override
  Widget build(BuildContext context) {
    final goal = (record.planned.title ?? 'Goal event').replaceFirst('Goal event: your ', '');
    final secs = (record.row.endedAt ?? record.row.startedAt).difference(record.row.startedAt).inSeconds;
    final time = '${secs ~/ 3600 > 0 ? '${secs ~/ 3600}:' : ''}${((secs % 3600) ~/ 60).toString().padLeft(secs ~/ 3600 > 0 ? 2 : 1, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
    return GameCard(
      key: const ValueKey('goal-celebration'),
      accent: AppColors.warning,
      glow: true,
      child: Column(children: [
        const Icon(Icons.emoji_events_rounded, size: 56, color: AppColors.warning),
        const SizedBox(height: 8),
        Text('$goal complete', key: const ValueKey('goal-title'), textAlign: TextAlign.center, style: AppType.titleL.copyWith(fontSize: 28)),
        const SizedBox(height: 4),
        Text(time, key: const ValueKey('goal-time'), style: const TextStyle(fontFamily: 'Oxanium', fontSize: 40, fontWeight: FontWeight.w800)),
        if (record.row.avgHr != null) Text('Average heart rate ${record.row.avgHr!.round()} bpm', key: const ValueKey('goal-hr'), style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        const Chip(key: ValueKey('goal-achievement'), avatar: Icon(Icons.military_tech_rounded, size: 18), label: Text('Goal completed')),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ]);
}
