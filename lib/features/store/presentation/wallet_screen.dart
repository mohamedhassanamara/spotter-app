import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/common.dart';
import '../../../core/db/database.dart';
import '../../../core/ui/ui.dart';
import '../data/store_providers.dart';
import '../domain/credit_rules.dart';
import 'store_widgets.dart';

enum WalletFilter {
  all('All'),
  earned('Earned'),
  spent('Spent'),
  reversed('Reversed');

  const WalletFilter(this.label);
  final String label;

  bool matches(CreditLedgerData r) => switch (this) {
        all => true,
        earned => r.kind == 'earn' || r.kind == 'grant' || (r.kind == 'adjust' && r.amount > 0),
        spent => r.kind == 'spend' || r.kind == 'penalty' || (r.kind == 'adjust' && r.amount < 0),
        reversed => r.kind == 'reversal',
      };
}

/// The wallet history: the ledger itself, newest first, filterable. Every row is one transaction; the balance is their sum.
class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  WalletFilter _filter = WalletFilter.all;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ledger = ref.watch(ledgerProvider);
    final loading = ledger.isLoading && !ledger.hasValue;
    final rows = ledger.value ?? const <CreditLedgerData>[];
    final balance = ref.watch(creditsBalanceProvider).value ?? 0;
    final shown = rows.where(_filter.matches).toList();
    final df = DateFormat('EEE d MMM · HH:mm');
    return Scaffold(
      key: const ValueKey('wallet-screen'),
      appBar: AppBar(title: const Text('Wallet')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          SCard(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SLabel('Balance'),
                  const SizedBox(height: 4),
                  CreditAmount(balance, animate: true, coin: 24, style: AppType.displayL.copyWith(color: t.text)),
                ]),
              ),
              RollingText(loading ? ' ' : '${rows.length} transactions', align: TextAlign.end, style: AppType.caption.copyWith(color: t.textSecondary)),
            ]),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final f in WalletFilter.values) Pill(f.label, key: ValueKey('wallet-filter-${f.name}'), selected: _filter == f, onTap: () => setState(() => _filter = f)),
          ]),
          const SizedBox(height: 12),
          Swap(
            id: (loading, _filter),
            alignment: Alignment.topCenter,
            child: loading
                ? const SkeletonBox(height: 320, radius: Radii.card)
                : shown.isEmpty
                ? const EmptyState(icon: Icons.receipt_long_rounded, title: 'Nothing here yet')
                : ListCard(children: [
              for (final r in shown)
                ListRow(
                  key: ValueKey('ledger-${r.id}'),
                  icon: _icon(r),
                  iconColor: r.amount >= 0 ? t.mint : t.textSecondary,
                  title: Text(_title(r)),
                  subtitle: Text([
                    df.format(r.at),
                    if (r.note.isNotEmpty) creditNoteText(r.reason, r.note),
                    if (r.uncapped != null) 'daily cap (${r.uncapped})',
                  ].join(' · ')),
                  maxSubtitleLines: 2,
                  chevron: false,
                  trailing: Text(
                    '${r.amount > 0 ? '+' : ''}${formatCredits(r.amount)}',
                    style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, fontFeatures: AppType.tabular, color: r.amount > 0 ? t.mint : (r.amount < 0 ? t.text : t.textSecondary)),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }

  static String _title(CreditLedgerData r) => switch (r.kind) {
        'spend' => r.reason.startsWith('reward:') ? 'Real-life reward' : 'Store purchase',
        'reversal' => 'Reversed: ${CreditReason.tryParse(r.reason)?.label ?? r.reason}',
        'adjust' => 'Debug adjustment',
        'penalty' => 'Ego lifting penalty',
        _ => CreditReason.tryParse(r.reason)?.label ?? r.reason,
      };

  static IconData _icon(CreditLedgerData r) => switch (r.kind) {
        'spend' => Icons.shopping_bag_outlined,
        'reversal' => Icons.undo_rounded,
        'adjust' => Icons.build_outlined,
        'penalty' => Icons.gavel_rounded,
        'grant' => Icons.card_giftcard_rounded,
        _ => switch (CreditReason.tryParse(r.reason)) {
            CreditReason.workout => Icons.fitness_center_rounded,
            CreditReason.cardio => Icons.directions_run_rounded,
            CreditReason.weeklyTarget => Icons.event_available_rounded,
            CreditReason.pr => Icons.emoji_events_rounded,
            CreditReason.rankDivision || CreditReason.rankTier => Icons.trending_up_rounded,
            CreditReason.streak => Icons.local_fire_department_rounded,
            CreditReason.challenge => Icons.flag_rounded,
            CreditReason.achievement => Icons.workspace_premium_rounded,
            CreditReason.comeback => Icons.replay_rounded,
            CreditReason.levelUp => Icons.military_tech_rounded,
            CreditReason.targetRun => Icons.date_range_rounded,
            CreditReason.monthly => Icons.calendar_month_rounded,
            CreditReason.cardioWeek => Icons.favorite_rounded,
            CreditReason.mascotIncome => Icons.savings_rounded,
            CreditReason.perk => Icons.auto_awesome_rounded,
            CreditReason.refund => Icons.undo_rounded,
            CreditReason.dailyTask => Icons.task_alt_rounded,
            CreditReason.dailyAll => Icons.celebration_rounded,
            _ => Icons.add_circle_outline_rounded,
          },
      };
}
