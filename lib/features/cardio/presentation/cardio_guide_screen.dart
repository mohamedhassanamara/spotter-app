import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_zones.dart';
import '../domain/modality.dart';
import '../domain/session_text.dart';

/// "How your plan works": three swipeable cards, shown once and reachable from the ⓘ on the Cardio tab.
class CardioGuideScreen extends ConsumerStatefulWidget {
  const CardioGuideScreen({super.key});

  @override
  ConsumerState<CardioGuideScreen> createState() => _CardioGuideScreenState();
}

class _CardioGuideScreenState extends ConsumerState<CardioGuideScreen> {
  final _pages = PageController();
  var _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(cardioSnapshotProvider).value;
    final settings = ref.watch(currentCardioSettingsProvider);
    final zones = snap == null ? null : zonesFor(snap, settings, CardioModality.treadmill);
    final bike = snap == null ? null : zonesFor(snap, settings, CardioModality.bike);
    final cards = <(IconData, String, List<String>)>[
      (
        Icons.favorite_rounded,
        'Your heart rate sets the effort',
        [
          'Every session tells you how hard to go with a heart-rate range, not a speed or a machine level.',
          if (zones != null) ...[
            for (final z in [1, 2, 3, 4]) '${zoneLabel(z, zones)}: ${effortCue(z)}',
          ],
          'Most sessions are Easy: slow enough to talk. That is where your engine grows.',
        ],
      ),
      (
        Icons.trending_up_rounded,
        'The plan adapts to you',
        [
          'After each session you tell us how it felt: easy, just right, hard, or couldn\'t finish.',
          'Easy and in the right range? The next step comes sooner. Hard? We repeat it before moving on.',
          'Miss a week and we ease back in. Every change comes with a reason, in plain words.',
        ],
      ),
      (
        Icons.swap_horiz_rounded,
        'Switch machines any time',
        [
          'Before a session you can swap the machine: bike, stair machine, elliptical, treadmill or outside.',
          'The goal stays the same: same time, same effort. A walk-run becomes faster / slower intervals on a machine.',
          if (bike != null) 'On the bike your ranges sit lower (Easy is ${bike.zone(2).low}–${bike.zone(2).high} bpm): your heart beats slower when your legs do all the work.',
        ],
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('How your plan works'),
        leading: IconButton(key: const ValueKey('guide-close'), icon: const Icon(Icons.close_rounded), onPressed: () => context.canPop() ? context.pop() : context.go('/cardio')),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: PageView(
              key: const ValueKey('guide-pages'),
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (final c in cards)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(c.$1, size: 48, color: AppColors.warning),
                      const SizedBox(height: 16),
                      Text(c.$2, style: AppType.titleL),
                      const SizedBox(height: 12),
                      for (final line in c.$3) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(line, style: const TextStyle(fontSize: 16, height: 1.35))),
                    ]),
                  ),
              ],
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < cards.length; i++)
              Container(margin: const EdgeInsets.all(4), width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: i == _page ? AppColors.warning : AppColors.outline)),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('guide-next'),
                onPressed: () {
                  if (_page < cards.length - 1) {
                    _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
                  } else {
                    context.canPop() ? context.pop() : context.go('/cardio');
                  }
                },
                child: Text(_page < cards.length - 1 ? 'Next' : 'Got it'),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
