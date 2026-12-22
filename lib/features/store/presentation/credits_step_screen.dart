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
import 'store_widgets.dart';

/// The last screen after Finish, when the workout earned credits: the total counting up, then what it was for, line by line.
class CreditsStepScreen extends ConsumerStatefulWidget {
  const CreditsStepScreen({super.key});

  @override
  ConsumerState<CreditsStepScreen> createState() => _CreditsStepScreenState();
}

class _CreditsStepScreenState extends ConsumerState<CreditsStepScreen> {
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
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const AfterSkipButton(),
            const Spacer(),
            Text('CREDITS', textAlign: TextAlign.center, style: AppType.displayL.copyWith(letterSpacing: 4, fontSize: 24)),
            const SizedBox(height: 18),
            Center(
              child: Burst(
                playOnBuild: !still,
                color: AppColors.credit,
                radius: 70,
                sparks: 14,
                delay: const Duration(milliseconds: 900),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const CoinIcon(size: 40),
                  const SizedBox(width: 10),
                  CountUpText(
                    total.toDouble(),
                    from: 0,
                    key: const ValueKey('credits-step-total'),
                    duration: still ? Duration.zero : const Duration(milliseconds: 1100),
                    format: (v) => '+${formatCredits(v.round())}',
                    style: AppType.displayL.copyWith(fontSize: 56, color: AppColors.ink(AppColors.credit), fontFeatures: AppType.tabular),
                  ),
                ]),
              ),
            ),
            if (balance != null) ...[
              const SizedBox(height: 6),
              Text('Balance ${formatCredits(balance)}', textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: t.textSecondary)),
            ],
            const SizedBox(height: 22),
            SCard(
              child: Column(children: [
                for (final (i, l) in lines.indexed)
                  FadeUp(
                    delay: still ? Duration.zero : Duration(milliseconds: 500 + 120 * i),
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
    );
  }
}
