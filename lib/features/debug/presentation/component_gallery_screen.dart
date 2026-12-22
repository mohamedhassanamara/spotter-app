import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../../../core/widgets/common.dart';
import '../../../core/ui/ui.dart';
import '../../ranks/presentation/rank_hero_card.dart';
import '../../ranks/domain/ranks.dart';

/// Debug: every component of the redesign on one scrolling page (docs/redesign). Golden-tested.
class ComponentGalleryScreen extends StatefulWidget {
  const ComponentGalleryScreen({super.key, this.staticFrame = false});

  /// Golden tests: no entrance animations, no shimmer.
  final bool staticFrame;

  @override
  State<ComponentGalleryScreen> createState() => _ComponentGalleryScreenState();
}

class _ComponentGalleryScreenState extends State<ComponentGalleryScreen> {
  String _seg = 'a';
  int _pill = 0;
  int _tab = 0;
  double _bar = 0.62;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mq = MediaQuery.of(context);
    var i = 0;
    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: SLabel(title)),
            child,
          ]),
        );
    Widget item(Widget w) => widget.staticFrame ? w : Entrance(index: i++, child: w);
    return Scaffold(
      appBar: AppBar(title: const Text('Component gallery')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(t.screenMargin, 8, t.screenMargin, 40 + mq.padding.bottom),
        children: [
          item(section('Rank hero (Silver 2; every tier has its own color)', Column(children: [
            RankHeroCard(overall: RankScore.of(Tier.silver, division: 2, rr: 20), level: 15, levelProgress: 0.14, xpInto: 782, xpForNext: 5809),
            const SizedBox(height: 12),
            RankHeroCard(overall: RankScore.of(Tier.gold, division: 1, rr: 64), level: 31, levelProgress: 0.5, xpInto: 2100, xpForNext: 4200),
            const SizedBox(height: 12),
            RankHeroCard(overall: RankScore.of(Tier.immortal, rr: 40), level: 60, levelProgress: 0.8, xpInto: 8000, xpForNext: 10000),
          ]))),
          item(section('Rank hero (unranked)', const RankHeroCard(overall: null, level: 1, levelProgress: 0, xpInto: 0, xpForNext: 100))),
          item(section(
            'Buttons',
            Column(children: [
              SButton(label: 'Start workout', trailingIcon: Icons.play_circle_fill_rounded, onPressed: () {}),
              const SizedBox(height: 10),
              SButton(label: 'Secondary', variant: SButtonVariant.secondary, onPressed: () {}),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: SButton(label: 'Text', variant: SButtonVariant.text, compact: true, onPressed: () {})),
                const SizedBox(width: 10),
                Expanded(child: SButton(label: 'Delete', variant: SButtonVariant.destructive, compact: true, onPressed: () {})),
                const SizedBox(width: 10),
                const Expanded(child: SButton(label: 'Disabled', compact: true)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                SIconButton(icon: Icons.settings_outlined, label: 'Settings', onPressed: () {}),
                const SizedBox(width: 8),
                SIconButton(icon: Icons.add_rounded, label: 'Add', onPressed: () {}),
              ]),
            ]),
          )),
          item(section(
            'Stat cards',
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: StatCard(
                    value: widget.staticFrame ? const Text('71') : const CountUpText(71),
                    label: 'Readiness',
                    detail: const Text('Green · HRV 63 · RHR 56 · Sleep 7h24'),
                    chipIcon: Icons.favorite_rounded,
                    onTap: () {},
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StatCard(
                    value: widget.staticFrame ? const Text('177') : const CountUpText(177),
                    label: 'day streak',
                    detail: const Text('Longest 177 days'),
                    chipIcon: Icons.local_fire_department_rounded,
                    chipColor: t.streak,
                    onTap: () {},
                  ),
                ),
              ]),
            ),
          )),
          item(section(
            'List card',
            ListCard(children: [
              ListRow(icon: Icons.directions_run_rounded, title: const Text("Today's cardio"), subtitle: const Text('30 min easy walk-run · 142–154 bpm'), onTap: () {}),
              ListRow(icon: Icons.accessibility_new_rounded, iconColor: AppColors.green, title: const Text('Recovery'), subtitle: const Text('Ready: chest, triceps · Recovering: quads'), onTap: () {}),
              const ListRow(icon: Icons.info_outline_rounded, title: Text('Row without action'), chevron: false),
            ]),
          )),
          item(section(
            'Progress bars and ring',
            SCard(
              child: Column(children: [
                SProgressBar(value: _bar),
                const SizedBox(height: 14),
                SProgressBar(value: 0.3, gradient: tierGradients[3], height: 8),
                const SizedBox(height: 14),
                Row(children: [
                  const SRing(value: 0.71, size: 64, stroke: 7, child: Text('71')),
                  const SizedBox(width: 16),
                  Expanded(child: SButton(label: 'Change value', variant: SButtonVariant.secondary, compact: true, onPressed: () => setState(() => _bar = _bar > 0.5 ? 0.2 : 0.9))),
                ]),
              ]),
            ),
          )),
          item(section(
            'Icon chips',
            Row(children: [
              const IconChip(icon: Icons.favorite_rounded),
              const SizedBox(width: 10),
              IconChip(icon: Icons.local_fire_department_rounded, color: t.streak),
              const SizedBox(width: 10),
              IconChip(icon: Icons.bolt_rounded, color: AppColors.xp),
              const SizedBox(width: 10),
              IconChip(icon: Icons.warning_amber_rounded, color: t.danger),
            ]),
          )),
          item(section(
            'Chips, pills and segmented control',
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, children: [
                for (final (k, l) in ['All', 'Chest', 'Back', 'Legs'].indexed) Pill(l, selected: _pill == k, onTap: () => setState(() => _pill = k)),
                Pill('Ready', color: AppColors.green),
                Pill('Fatigued', icon: Icons.bolt_rounded, color: AppColors.red),
              ]),
              const SizedBox(height: 12),
              SSegmented<String>(
                segments: const [SSegment('a', 'Routines'), SSegment('b', 'Library')],
                selected: _seg,
                onChanged: (v) => setState(() => _seg = v),
              ),
            ]),
          )),
          item(section(
            'Tab bar',
            FloatingTabBar(
              currentIndex: _tab,
              onSelect: (v) => setState(() => _tab = v),
              tabs: const [
                TabSpec(TabGlyph.house, 'Home', ValueKey('g-home')),
                TabSpec(TabGlyph.dumbbell, 'Train', ValueKey('g-train')),
                TabSpec(TabGlyph.heartPulse, 'Cardio', ValueKey('g-cardio')),
                TabSpec(TabGlyph.risingChart, 'Progress', ValueKey('g-progress')),
                TabSpec(TabGlyph.person, 'Profile', ValueKey('g-profile')),
              ],
            ),
          )),
          item(section(
            'Sheet, dialog, snackbar',
            Row(children: [
              Expanded(
                child: SButton(
                  label: 'Sheet',
                  variant: SButtonVariant.secondary,
                  compact: true,
                  onPressed: () => showAppSheet<void>(
                    context: context,
                    builder: (_) => AppSheet(title: 'Sheet title', subtitle: 'Slides up on a spring', children: [
                      ListCard(children: [
                        ListRow(icon: Icons.swap_horiz_rounded, title: const Text('Replace exercise'), onTap: () {}),
                        ListRow(icon: Icons.delete_outline_rounded, iconColor: AppColors.danger, title: const Text('Remove'), chevron: false, onTap: () {}),
                      ]),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SButton(
                  label: 'Dialog',
                  variant: SButtonVariant.secondary,
                  compact: true,
                  onPressed: () => showAppDialog<bool>(
                    context: context,
                    builder: (ctx) => AppDialog(
                      title: 'Finish workout?',
                      message: 'Sets that are not ticked are dropped.',
                      actions: [
                        AppDialog.cancelAction(ctx),
                        SButton(label: 'Finish', compact: true, onPressed: () => Navigator.of(ctx).pop(true)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: SButton(label: 'Snack', variant: SButtonVariant.secondary, compact: true, onPressed: () => showAppSnack(context, 'Saved', actionLabel: 'Undo'))),
            ]),
          )),
          item(section(
            'Container transform',
            OpenContainer<void>(
              transitionDuration: motion(context, Motion.slow),
              closedElevation: 0,
              openElevation: 0,
              closedColor: t.card,
              openColor: t.background,
              middleColor: t.card,
              closedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.cardRadius)),
              closedBuilder: (_, open) => ListRow(icon: Icons.open_in_full_rounded, title: const Text('Card that opens a detail'), subtitle: const Text('The card expands into the page'), onTap: open),
              openBuilder: (_, close) => Scaffold(
                appBar: AppBar(leading: SIconButton(icon: Icons.arrow_back_rounded, label: 'Back', onPressed: close)),
                body: const Center(child: Text('Detail page')),
              ),
            ),
          )),
          item(section('Skeleton', widget.staticFrame ? const SizedBox(height: 0) : const Column(children: [SkeletonCard(height: 90), SizedBox(height: 10), SkeletonBox(height: 16, width: 180)]))),
          item(section('Empty state', const SizedBox(height: 260, child: EmptyState(icon: Icons.fitness_center_rounded, title: 'No routines yet', message: 'Build your first routine to start training.')))),
          item(section(
            'Type scale',
            SCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Large title 34', style: AppType.largeTitle),
                Text('Title 24', style: AppType.titleL),
                Text('Row title 17', style: AppType.title),
                Text('Body 16 regular', style: AppType.body),
                Text('Body small 14', style: AppType.bodyS.copyWith(color: t.textSecondary)),
                Text('Caption 12', style: AppType.caption.copyWith(color: t.textSecondary)),
                const SLabel('Label 11 uppercase'),
                const SizedBox(height: 6),
                Text('1,234  71  177', style: AppType.displayXL),
              ]),
            ),
          )),
          item(section(
            'Palette',
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (n, c) in [
                ('bg', AppColors.background), ('card', AppColors.surface), ('raised', AppColors.surfaceHigh), ('track', AppColors.surfaceTop),
                ('mint', AppColors.primary), ('streak', AppColors.streak), ('text2', AppColors.textSecondary),
              ])
                Column(children: [
                  Container(width: 44, height: 44, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(12), border: Border.all(color: t.hairline))),
                  const SizedBox(height: 4),
                  Text(n, style: AppType.caption.copyWith(color: t.textSecondary)),
                ]),
              for (var k = 0; k < tierColors.length; k++)
                Column(children: [
                  Container(width: 44, height: 44, decoration: BoxDecoration(color: tierColors[k], borderRadius: BorderRadius.circular(12))),
                  const SizedBox(height: 4),
                  Text(Tier.values[k].label.substring(0, 3), style: AppType.caption.copyWith(color: t.textSecondary)),
                ]),
            ]),
          )),
        ],
      ),
    );
  }
}
