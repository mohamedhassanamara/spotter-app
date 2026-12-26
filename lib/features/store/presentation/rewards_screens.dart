import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/widgets/common.dart';
import '../../../core/db/database.dart';
import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../data/store_providers.dart';
import '../data/store_repository.dart';
import '../domain/boosts_shields.dart';
import 'purchase_flow.dart';
import 'store_widgets.dart';

/// My rewards: the real-life rewards I priced myself. Buying one records it with the date (honor system).
class MyRewardsSection extends ConsumerWidget {
  const MyRewardsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final rewards = ref.watch(rewardsProvider).value ?? const <RealReward>[];
    final redemptions = ref.watch(redemptionsProvider).value ?? const <RewardRedemption>[];
    final now = ref.watch(clockProvider)();
    DateTime? last(int id) => redemptions.where((r) => r.rewardId == id).map((r) => r.at).fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(
        'Treats for yourself',
        padding: const EdgeInsets.fromLTRB(0, 24, 0, 0),
        trailing: TextButton(key: const ValueKey('reward-history'), onPressed: () => context.push(Routes.rewardHistory), child: const Text('History')),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text('Real ones. You decide what they are and what they cost.', style: AppType.bodyS.copyWith(color: t.textSecondary)),
      ),
      Rows(children: [
        for (final r in rewards)
          () {
            final cooldown = rewardAvailableAt(cooldownDays: r.cooldownDays, lastRedeemed: last(r.id));
            final waiting = cooldown != null && now.isBefore(cooldown);
            return PlainRow(
              key: ValueKey('reward-${r.id}'),
              leading: Text(r.emoji, style: const TextStyle(fontSize: 24)),
              leadingWidth: 42,
              title: r.name,
              detail: waiting ? cooldownLabel(cooldown, now) : (r.cooldownDays == null ? null : (r.cooldownDays == 1 ? 'Once a day' : 'Once every ${r.cooldownDays} days')),
              chevron: false,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                ItemStateTag(price: r.price, locked: waiting ? 'Later' : null),
                IconButton(tooltip: 'Edit ${r.name}', icon: Icon(Icons.edit_outlined, size: 20, color: t.textSecondary), onPressed: () => showRewardEditor(context, ref, r)),
              ]),
              onTap: waiting ? null : () => runPurchase(context, ref, PurchaseSubject.reward(r)),
            );
          }(),
        PlainRow(
          key: const ValueKey('reward-add'),
          leading: Icon(Icons.add_rounded, color: t.text),
          leadingWidth: 42,
          title: 'Add a treat',
          chevron: false,
          onTap: () => showRewardEditor(context, ref, null),
        ),
      ]),
    ]);
  }
}

Future<void> showRewardEditor(BuildContext context, WidgetRef ref, RealReward? r) =>
    showAppSheet<void>(context: context, builder: (_) => _RewardEditor(reward: r));

class _RewardEditor extends ConsumerStatefulWidget {
  const _RewardEditor({this.reward});
  final RealReward? reward;

  @override
  ConsumerState<_RewardEditor> createState() => _RewardEditorState();
}

class _RewardEditorState extends ConsumerState<_RewardEditor> {
  late final _name = TextEditingController(text: widget.reward?.name ?? '');
  late final _emoji = TextEditingController(text: widget.reward?.emoji ?? '🎁');
  late final _price = TextEditingController(text: widget.reward == null ? '' : '${widget.reward!.price}');
  late int? _cooldown = widget.reward?.cooldownDays;
  String? _error;

  static const _cooldowns = <int?>[null, 1, 3, 7, 14, 30];

  @override
  void dispose() {
    _name.dispose();
    _emoji.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      await ref.read(storeRepositoryProvider).saveReward(
            id: widget.reward?.id,
            name: _name.text,
            emoji: _emoji.text,
            price: int.tryParse(_price.text) ?? 0,
            cooldownDays: _cooldown,
            now: ref.read(clockProvider)(),
          );
      if (mounted) Navigator.of(context).pop();
    } on StoreRefusal catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppSheet(title: widget.reward == null ? 'New treat' : 'Edit treat', children: [
      Row(children: [
        SizedBox(
          width: 72,
          child: TextField(
            key: const ValueKey('reward-emoji'),
            controller: _emoji,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26),
            maxLength: 4,
            decoration: const InputDecoration(counterText: '', labelText: 'Icon'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            key: const ValueKey('reward-name'),
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Name', hintText: 'Cheat meal'),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey('reward-price'),
        controller: _price,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(labelText: 'Price in credits', prefixIcon: Padding(padding: EdgeInsets.all(14), child: CoinIcon(size: 18))),
      ),
      const SizedBox(height: 16),
      SLabel('How often'),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final c in _cooldowns)
          Pill(c == null ? 'Any time' : (c == 1 ? 'Daily' : (c == 7 ? 'Weekly' : (c == 30 ? 'Monthly' : '$c days'))), selected: _cooldown == c, onTap: () => setState(() => _cooldown = c)),
      ]),
      Reveal(child: _error == null ? null : Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: AppType.bodyS.copyWith(color: t.danger)))),
      const SizedBox(height: 18),
      SButton(key: const ValueKey('reward-save'), label: 'Save', onPressed: _save),
      if (widget.reward != null) ...[
        const SizedBox(height: 8),
        SButton(
          label: 'Delete',
          variant: SButtonVariant.destructive,
          onPressed: () async {
            await ref.read(storeRepositoryProvider).deleteReward(widget.reward!.id);
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ],
    ]);
  }
}

/// Every real-life reward bought, newest first.
class RewardHistoryScreen extends ConsumerWidget {
  const RewardHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final loaded = ref.watch(redemptionsProvider);
    final rows = loaded.value ?? const <RewardRedemption>[];
    final df = DateFormat('EEE d MMM y');
    return Scaffold(
      appBar: AppBar(title: const Text('Treats you bought')),
      body: Swap(id: (loaded.hasValue, rows.isEmpty), fill: true, child: !loaded.hasValue && !loaded.hasError
          ? const SkeletonList()
          : rows.isEmpty
          ? const EmptyState(icon: Icons.card_giftcard_rounded, title: 'Nothing yet', message: 'Treats you buy show up here with their date.')
          : ListView(padding: EdgeInsets.all(t.screenMargin), children: [
              ListCard(children: [
                for (final r in rows)
                  ListRow(
                    leading: Text(r.emoji, style: const TextStyle(fontSize: 24)),
                    title: Text(r.name),
                    subtitle: Text(df.format(r.at)),
                    chevron: false,
                    trailing: CreditAmount(r.price),
                  ),
              ]),
            ])),
    );
  }
}
