import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/game_ui.dart';
import '../../workout/domain/after_workout.dart';
import '../../workout/presentation/after_workout_screens.dart';
import '../data/credits_repository.dart';
import '../data/store_providers.dart';
import '../domain/credit_rules.dart';
import 'coin_flight.dart';
import 'store_widgets.dart';

/// The last screen after Finish, when the workout earned credits: what it was for, line by line, and its coins flying into the
/// total, which counts them as they land.
class CreditsStepScreen extends ConsumerStatefulWidget {
  const CreditsStepScreen({super.key});

  @override
  ConsumerState<CreditsStepScreen> createState() => _CreditsStepScreenState();
}

class _CreditsStepScreenState extends ConsumerState<CreditsStepScreen> with SingleTickerProviderStateMixin {
  /// The coins fly from the list into the total, and the number follows the ones that landed.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250));
  final _area = GlobalKey(), _coin = GlobalKey(), _list = GlobalKey();
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = ref.watch(lastSummaryProvider);
    final lines = s?.credits ?? const <PaidCredit>[];
    final total = s?.creditsTotal ?? 0;
    final balance = ref.watch(creditsBalanceProvider).value;
    final capped = lines.any((l) => l.uncapped != null);
    final still = reduceMotion(context);
    return Scaffold(
      key: const ValueKey('credits-step'),
      body: CustomPaint(
        key: _area,
        foregroundPainter: still ? null : CoinFlightPainter(progress: _c, count: _coins, size: 26, from: () => centerOf(_list, _area), to: () => centerOf(_coin, _area)),
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const AfterSkipButton(),
            const Spacer(),
            Text('CREDITS', textAlign: TextAlign.center, style: AppType.displayL.copyWith(letterSpacing: 4, fontSize: 24)),
            const SizedBox(height: 18),
            Center(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final landed = CoinFlightPainter.landed(_c.value);
                  // The coin swells a little with every one it takes in.
                  final gulp = landed > 0 && landed < 1 ? 1 + 0.09 * math.sin(landed * _coins * math.pi).abs() : 1.0;
                  return Row(mainAxisSize: MainAxisSize.min, children: [
                    Burst(
                      trigger: landed >= 1 && !still ? true : null,
                      color: AppColors.credit,
                      power: BurstPower.medium,
                      radius: 84,
                      sparks: 20,
                      onImpact: Haptics.success,
                      child: Transform.scale(scale: gulp, child: KeyedSubtree(key: _coin, child: const CoinIcon(size: 40))),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '+${formatCredits((total * landed).round())}',
                      key: const ValueKey('credits-step-total'),
                      style: AppType.displayL.copyWith(fontSize: 56, color: AppColors.ink(AppColors.credit), fontFeatures: AppType.tabular),
                    ),
                  ]);
                },
              ),
            ),
            if (balance != null) ...[
              const SizedBox(height: 6),
              Text('Balance ${formatCredits(balance)}', textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: t.textSecondary)),
            ],
            const SizedBox(height: 22),
            SCard(
              key: _list,
              child: Column(children: [
                for (final (i, l) in lines.indexed)
                  FadeUp(
                    delay: still ? Duration.zero : Duration(milliseconds: 80 + 70 * i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(l.reason.label, style: AppType.body.copyWith(fontWeight: FontWeight.w600)),
                            if (l.note.isNotEmpty) Text(creditNoteText(l.reason.name, l.note), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(color: t.textSecondary)),
                          ]),
                        ),
                        if (l.uncapped != null && l.uncapped! > l.amount)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Text('${l.uncapped}', style: AppType.caption.copyWith(color: t.textTertiary, decoration: TextDecoration.lineThrough)),
                          ),
                        CreditAmount(l.amount, coin: 14),
                      ]),
                    ),
                  ),
              ]),
            ),
            if (capped) ...[
              const SizedBox(height: 10),
              Text('Daily cap reached: the rest of today\'s workouts still count for XP and ranks.',
                  textAlign: TextAlign.center, style: AppType.caption.copyWith(color: t.textSecondary)),
            ],
            const Spacer(),
            BigButton(
              key: const ValueKey('after-continue'),
              label: s == null || stepAfter(s, AfterStep.credits) == null ? 'Done' : 'Continue',
              icon: Icons.check_rounded,
              onPressed: () => advanceAfterWorkout(context, s, AfterStep.credits),
            ),
          ]),
        ),
      ),
      ),
    );
  }

  static const _coins = 9;
}
