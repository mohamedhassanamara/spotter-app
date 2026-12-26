import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/domain/training.dart';
import '../../../core/ui/ui.dart';
import '../../gamification/domain/xp.dart';
import '../domain/credit_rules.dart';
import '../domain/ego_penalty.dart';

/// The Ego Meter: the ego-lifting penalty drawn as a game debuff. A hex emblem for the level (Clean → Banished), a segmented
/// track split at each level's threshold, the debuffs as chips, and the way out (clean workouts). Home shows [EgoMeterCard], the
/// workout summary [EgoMeterResult]; both open [showEgoMeterRules].

Color egoTierColor(PenaltyTier t) => switch (t) {
      PenaltyTier.none => AppColors.green,
      PenaltyTier.xpCut => AppColors.yellow,
      PenaltyTier.noDeal => AppColors.streak,
      PenaltyTier.lockedLooks => AppColors.red,
      PenaltyTier.deductions => Color.lerp(AppColors.red, AppColors.xp, 0.45)!,
    };

IconData egoTierIcon(PenaltyTier t) => switch (t) {
      PenaltyTier.none => Icons.verified_rounded,
      PenaltyTier.xpCut => Icons.warning_amber_rounded,
      PenaltyTier.noDeal => Icons.gps_fixed_rounded,
      PenaltyTier.lockedLooks => Icons.lock_rounded,
      PenaltyTier.deductions => Icons.gavel_rounded,
    };

/// The debuffs of [t] as short chips (icon, text).
List<(IconData, String)> egoDebuffs(PenaltyTier t) => [
      if (t.cutsXp) (Icons.trending_down_rounded, '−${((1 - t.xpFactor) * 100).round()}% XP'),
      if (t.hidesDeal) (Icons.sell_rounded, 'No daily deal'),
      if (t.locksLooks) (Icons.lock_rounded, 'Looks locked'),
      if (t.deducts) (Icons.remove_circle_rounded, '−${EgoPenaltyRules.xpPerEgoSet} XP −${EgoPenaltyRules.creditsPerEgoSet} cr / ego set'),
    ];

// ───────────────────────────── Pieces ─────────────────────────────

/// The level's emblem: a hexagon in the level's color with its glyph; it glows while a penalty is on.
class EgoEmblem extends StatelessWidget {
  const EgoEmblem(this.tier, {super.key, this.size = 56, this.dim = false});
  final PenaltyTier tier;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final c = dim ? context.tokens.textTertiary : egoTierColor(tier);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _HexPainter(color: c, glow: !dim && tier != PenaltyTier.none, track: context.tokens.card),
          child: Center(child: Icon(egoTierIcon(tier), size: size * 0.44, color: c)),
        ),
      ),
    );
  }
}

class _HexPainter extends CustomPainter {
  _HexPainter({required this.color, required this.glow, required this.track});
  final Color color, track;
  final bool glow;

  Path _hex(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = math.pi / 3 * i - math.pi / 2;
      final pt = c + Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 * 0.92;
    final outer = _hex(c, r);
    if (glow) canvas.drawPath(outer, Paint()..color = color.withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawPath(
      outer,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.alphaBlend(color.withValues(alpha: 0.30), track), Color.alphaBlend(color.withValues(alpha: 0.10), track)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(outer, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = color);
    canvas.drawPath(_hex(c, r * 0.78), Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = color.withValues(alpha: 0.35));
  }

  @override
  bool shouldRepaint(_HexPainter old) => old.color != color || old.glow != glow || old.track != track;
}

/// The segmented track: one pip per point, grouped by level, each group with its level's glyph and name under it. It moves from the
/// points it showed to the new ones; with [from] it reveals the change when it first appears (the workout summary): the points added show
/// faintly before they fill in, the points cleansed drain.
class EgoMeterTrack extends StatelessWidget {
  const EgoMeterTrack({super.key, required this.points, this.from});
  final int points;
  final int? from;

  @override
  Widget build(BuildContext context) {
    final before = from;
    if (before == null) return FollowValue(value: points.toDouble(), duration: Motion.emphasized, builder: (context, v) => _track(context, v, v));
    // The old points stand until the summary's cards have come in.
    return GainReveal(from: before.toDouble(), to: points.toDouble(), delay: const Duration(milliseconds: 800), builder: _track);
  }

  Widget _track(BuildContext context, double v, double ghost) {
    final t = context.tokens;
    final current = PenaltyTier.of(points);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final tier in PenaltyTier.values.skip(1)) ...[
        if (tier != PenaltyTier.xpCut) const SizedBox(width: 6),
        Expanded(
          flex: tier.toPoints - tier.fromPoints + 1,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              for (var p = tier.fromPoints; p <= tier.toPoints; p++) ...[
                if (p != tier.fromPoints) const SizedBox(width: 3),
                Expanded(child: _Pip(fill: (v - (p - 1)).clamp(0.0, 1.0), ghost: (ghost - (p - 1)).clamp(0.0, 1.0), color: egoTierColor(tier), track: t.track)),
              ],
            ]),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(egoTierIcon(tier), size: 12, color: current.index >= tier.index ? egoTierColor(tier) : t.textTertiary),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  tier.title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: AppType.label.copyWith(fontSize: 9, letterSpacing: 0.6, color: current.index >= tier.index ? egoTierColor(tier) : t.textTertiary),
                ),
              ),
            ]),
          ]),
        ),
      ],
    ]);
  }
}

class _Pip extends StatelessWidget {
  const _Pip({required this.fill, required this.ghost, required this.color, required this.track});
  final double fill, ghost;
  final Color color, track;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 12,
      decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(3)),
      clipBehavior: Clip.antiAlias,
      child: Stack(fit: StackFit.expand, children: [
        FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: ghost,
          child: ColoredBox(color: color.withValues(alpha: SProgressBar.ghostOpacity)),
        ),
        FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: fill,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Colors.white, 0.3)!, color]),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6)],
            ),
          ),
        ),
      ]),
    );
  }
}

/// A small tinted chip: a debuff (red family) or a buff (mint).
class EgoChip extends StatelessWidget {
  const EgoChip({super.key, required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Flexible(child: Text(label, style: AppType.caption.copyWith(color: color, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

// ───────────────────────────── Home ─────────────────────────────

/// Home's Ego Meter: always there, so the rules are known before they cost anything. Tap for the rules.
class EgoMeterCard extends StatelessWidget {
  const EgoMeterCard({super.key, required this.state});
  final EgoPenaltyState state;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tier = state.tier;
    final color = egoTierColor(tier);
    final clean = tier == PenaltyTier.none;
    final next = PenaltyTier.values.where((x) => x.index > tier.index).firstOrNull;
    final toNext = next == null ? 0 : next.fromPoints - state.points;
    final cleanse = EgoPenaltyRules.cleanWorkoutsBelow(state.points, PenaltyTier.xpCut);
    // Nothing wrong: one quiet row. The whole meter comes out only when there is something to work off.
    if (clean) {
      return SCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        onTap: () => showEgoMeterRules(context, state),
        semanticLabel: 'Ego meter: ${state.points} of ${EgoPenaltyRules.maxPoints}, ${tier.title}. Tap for the rules.',
        child: Row(children: [
          EgoEmblem(tier, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Ego meter: ${tier.title}', style: AppType.title.copyWith(fontSize: 16, color: t.text)),
              Text(
                state.points == 0 || next == null ? 'No debuffs. Lift honest.' : '$toNext ego set${toNext == 1 ? '' : 's'} to ${next.title}',
                style: AppType.bodyS.copyWith(fontSize: 13, color: t.textSecondary),
              ),
            ]),
          ),
          Text('${state.points} / ${EgoPenaltyRules.maxPoints}', style: AppType.bodyS.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular)),
          Icon(Icons.chevron_right_rounded, size: 22, color: t.textSecondary),
        ]),
      );
    }
    return SCard(
      accent: color,
      glow: !clean,
      onTap: () => showEgoMeterRules(context, state),
      semanticLabel: 'Ego meter: ${state.points} of ${EgoPenaltyRules.maxPoints}, ${tier.title}. Tap for the rules.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Swap(id: tier, sized: false, child: EgoEmblem(tier, size: 58)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SLabel('Ego meter'),
              const SizedBox(height: 2),
              Swap(id: tier, child: Text(tier.title, style: AppType.titleL.copyWith(color: clean ? t.text : color))),
              Swap(id: tier, child: Text(clean ? 'No debuffs. Lift honest.' : tier.label, style: AppType.bodyS.copyWith(color: t.textSecondary))),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            RollingText('${state.points}', align: TextAlign.end, style: AppType.displayL.copyWith(color: clean ? t.text : color)),
            Text('/ ${EgoPenaltyRules.maxPoints}', style: AppType.caption.copyWith(color: t.textTertiary, fontFeatures: AppType.tabular)),
          ]),
        ]),
        const SizedBox(height: 16),
        EgoMeterTrack(points: state.points),
        const SizedBox(height: 14),
        Swap(
          id: tier,
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            if (clean)
              EgoChip(icon: Icons.bolt_rounded, label: 'Clean override +${XpRules.perCleanOverride} XP / set', color: t.mint)
            else
              for (final d in egoDebuffs(tier)) EgoChip(icon: d.$1, label: d.$2, color: color),
          ]),
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: t.hairline),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: SmoothColumn(children: [
              if (cleanse > 0)
                _Line(key: const ValueKey('cleanse'), icon: Icons.auto_fix_high_rounded, color: t.mint, text: 'Cleanse: ~$cleanse clean workout${cleanse == 1 ? '' : 's'}'),
              if (next != null)
                _Line(
                  key: const ValueKey('next'),
                  icon: Icons.arrow_upward_rounded,
                  color: egoTierColor(next),
                  text: '$toNext ego set${toNext == 1 ? '' : 's'} to ${next.title}',
                ),
              if (next == null) _Line(key: const ValueKey('max'), icon: Icons.priority_high_rounded, color: color, text: 'Maxed out. Every ego set costs you.'),
            ]),
          ),
          Text('Rules', style: AppType.bodyS.copyWith(color: t.textSecondary, fontWeight: FontWeight.w600)),
          Icon(Icons.chevron_right_rounded, size: 20, color: t.textSecondary),
        ]),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({super.key, required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(child: RollingText(text, maxLines: 2, style: AppType.bodyS.copyWith(color: context.tokens.text, fontWeight: FontWeight.w600))),
        ]),
      );
}

// ───────────────────────────── Summary ─────────────────────────────

/// The workout summary's Ego Meter: what this workout did to it (ego sets added, clean workout cleansed), the track filling from
/// before to after, a level change called out, and what the penalty cost this time.
class EgoMeterResult extends StatelessWidget {
  const EgoMeterResult({super.key, required this.egoSets, required this.before, required this.after, this.xpLost = 0, this.creditsLost = 0});
  final int egoSets, before, after, xpLost, creditsLost;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final was = PenaltyTier.of(before), now = PenaltyTier.of(after);
    final up = after > before || egoSets > 0;
    final delta = after - before;
    final color = up ? egoTierColor(now == PenaltyTier.none ? PenaltyTier.xpCut : now) : t.mint;
    // What it cost this time, then (when the level did not change: a change is called out on its own) the debuffs still on, without
    // the per-ego-set deduction already shown as a cost.
    final chips = [
      if (xpLost > 0) EgoChip(icon: Icons.diamond_outlined, label: '−$xpLost XP', color: egoTierColor(now)),
      if (creditsLost > 0) EgoChip(icon: Icons.toll_rounded, label: '−$creditsLost credits', color: egoTierColor(now)),
      if (now == was)
        for (final d in egoDebuffs(now).take(now.deducts ? 3 : 4)) EgoChip(icon: d.$1, label: d.$2, color: egoTierColor(now)),
    ];
    return SCard(
      accent: color,
      glow: true,
      onTap: () => showEgoMeterRules(context, EgoPenaltyState(points: after)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          PopIn(
            child: Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color, width: 2),
                boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 14)],
              ),
              child: Text(delta == 0 ? '±0' : (delta > 0 ? '+$delta' : '−${-delta}'), style: AppType.number.copyWith(color: color)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SLabel(up ? 'Ego meter' : 'Cleansed', color: color),
              const SizedBox(height: 2),
              Text(
                egoSets > 0 ? '$egoSets ego set${egoSets == 1 ? '' : 's'}' : 'Clean workout',
                style: AppType.title.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              Text('Meter $before → $after / ${EgoPenaltyRules.maxPoints}', style: AppType.bodyS.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular)),
            ]),
          ),
          EgoEmblem(now, size: 44),
        ]),
        const SizedBox(height: 16),
        EgoMeterTrack(points: after, from: before),
        if (now != was) ...[
          const SizedBox(height: 14),
          _TierChange(from: was, to: now),
        ],
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: chips),
        ],
      ]),
    );
  }
}

/// "LEVEL UP · Cursed" (worse) or "DEBUFF LIFTED · Warned" (better), with what the new level does.
class _TierChange extends StatelessWidget {
  const _TierChange({required this.from, required this.to});
  final PenaltyTier from, to;

  @override
  Widget build(BuildContext context) {
    final worse = to.index > from.index;
    final c = worse ? egoTierColor(to) : context.tokens.mint;
    return PopIn(
      delay: const Duration(milliseconds: 700),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: c.withValues(alpha: 0.5)),
        ),
        child: Row(children: [
          Icon(worse ? Icons.keyboard_double_arrow_up_rounded : Icons.keyboard_double_arrow_down_rounded, color: c),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(worse ? 'PENALTY UP · ${to.title.toUpperCase()}' : (to == PenaltyTier.none ? 'ALL DEBUFFS LIFTED' : 'DEBUFF LIFTED · ${to.title.toUpperCase()}'),
                  style: AppType.label.copyWith(color: c, fontSize: 12)),
              const SizedBox(height: 2),
              Text(
                worse
                    ? to.effects.last
                    : (to == PenaltyTier.none ? 'Back to clean. Full XP, deals and looks.' : '${from.label} is gone.'),
                style: AppType.bodyS.copyWith(color: context.tokens.text),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ───────────────────────────── Rules ─────────────────────────────

Future<void> showEgoMeterRules(BuildContext context, EgoPenaltyState state) =>
    showAppSheet<void>(context: context, builder: (_) => _EgoRulesSheet(state: state));

class _EgoRulesSheet extends StatelessWidget {
  const _EgoRulesSheet({required this.state});
  final EgoPenaltyState state;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final current = state.tier;
    return AppSheet(
      title: 'The Ego Meter',
      subtitle: 'Heavier is great, as long as the reps are real. Ego sets fill the meter; clean workouts drain it.',
      children: [
        const SLabel('Penalty levels'),
        const SizedBox(height: 8),
        for (final tier in PenaltyTier.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
              decoration: BoxDecoration(
                color: tier == current ? egoTierColor(tier).withValues(alpha: 0.10) : t.card,
                borderRadius: BorderRadius.circular(Radii.control),
                border: Border.all(color: tier == current ? egoTierColor(tier) : t.hairline, width: tier == current ? 1.5 : 0.5),
              ),
              child: Row(children: [
                EgoEmblem(tier, size: 38, dim: tier.index > current.index),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(tier.title, style: AppType.title.copyWith(color: tier == PenaltyTier.none ? t.text : egoTierColor(tier))),
                      const SizedBox(width: 8),
                      Text(
                        tier == PenaltyTier.none
                            ? '0 pts'
                            : (tier.fromPoints == tier.toPoints ? '${tier.fromPoints} pts' : '${tier.fromPoints}–${tier.toPoints} pts'),
                        style: AppType.caption.copyWith(color: t.textTertiary, fontFeatures: AppType.tabular),
                      ),
                      if (tier == current) ...[
                        const Spacer(),
                        Text('YOU', style: AppType.label.copyWith(color: egoTierColor(tier))),
                      ],
                    ]),
                    const SizedBox(height: 2),
                    Text(tier == PenaltyTier.none ? 'Full XP, deals and looks.' : '${tier.effects.join(' · ')}.',
                        style: AppType.bodyS.copyWith(color: t.textSecondary)),
                  ]),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 14),
        const SLabel('How points move'),
        const SizedBox(height: 8),
        ListCard(children: [
          ListRow(
            icon: Icons.add_circle_rounded,
            iconColor: AppColors.red,
            title: Text('Ego set  +${EgoPenaltyRules.perEgoSet}'),
            subtitle: Text('Heavier than suggested and more than ${LoggedSet.egoRepSlack} rep below your range (target 10: 9 is fine, 8 is ego). '
                'No ranks, no PRs.'),
            maxSubtitleLines: 3,
            chevron: false,
          ),
          ListRow(
            icon: Icons.auto_fix_high_rounded,
            iconColor: t.mint,
            title: Text('Clean workout  −${EgoPenaltyRules.cleanWorkoutRelief}'),
            subtitle: Text('${CreditRules.minWorkingSets}+ working sets and no ego set.'),
            maxSubtitleLines: 2,
            chevron: false,
          ),
          ListRow(
            icon: Icons.bolt_rounded,
            iconColor: AppColors.xp,
            title: Text('Clean override  −${EgoPenaltyRules.cleanOverrideRelief} more'),
            subtitle: Text('Heavier than suggested and still in your range: a real gain, +${XpRules.perCleanOverride} XP a set.'),
            maxSubtitleLines: 2,
            chevron: false,
          ),
        ]),
      ],
    );
  }
}
