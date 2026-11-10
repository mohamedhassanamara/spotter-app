import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_plan_repository.dart';
import '../data/cardio_send.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_schedule_providers.dart';
import '../data/cardio_zones.dart';
import '../data/cardio_session_actions.dart';
import '../domain/conversion.dart';
import '../domain/custom_workout.dart';
import '../domain/schedule.dart';
import '../domain/zones.dart';
import '../domain/intensity_options.dart';
import '../domain/modality.dart';
import '../domain/plan_models.dart';
import '../domain/session_text.dart';

/// Before every session: pick the machine (the goal stays the same) and an intensity, then send it to the Watch. The person starts and ends it in
/// Apple's Workout app; Spotter finds the workout in Health afterwards. A phone-only follow-along (steps and a timer, no heart rate) is optional.
class CardioPrepScreen extends ConsumerStatefulWidget {
  const CardioPrepScreen({super.key});

  @override
  ConsumerState<CardioPrepScreen> createState() => _CardioPrepScreenState();
}

String _choiceKey(PlannedSession s) => 'cardio_intensity_${s.key}';

class _CardioPrepScreenState extends ConsumerState<CardioPrepScreen> {
  CardioModality? _choice;
  Intensity? _kind;
  var _starting = false;

  @override
  void initState() {
    super.initState();
    // The choice made for this session earlier is remembered (the default is Optimized).
    final d = ref.read(cardioDraftProvider);
    if (d != null) {
      ref.read(databaseProvider).getSetting(_choiceKey(d.session)).then((v) {
        final k = Intensity.fromName(v);
        if (mounted && k != null && _kind == null) setState(() => _kind = k);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(cardioDraftProvider);
    final spec = ref.watch(cardioPlanSpecProvider).value;
    final snap = ref.watch(cardioSnapshotProvider).value;
    final settings = ref.watch(currentCardioSettingsProvider);
    final opts = draft == null ? null : ref.watch(intensityOptionsProvider(draft));
    if (draft == null || spec == null || opts == null) {
      return Scaffold(appBar: AppBar(title: const Text('Start cardio')), body: const Center(child: Text('Pick a session on the Cardio tab.')));
    }
    final machines = modalityOptions(spec.questionnaire);
    final kind = _kind != null && opts.options.any((o) => o.kind == _kind) ? _kind! : opts.defaultKind;
    final selected = opts.of(kind);
    final chosen = _choice ?? (machines.contains(selected.session.modality) || machines.isEmpty ? selected.session.modality : machines.first);
    final option = onMachine(selected, chosen);
    final session = option.session;
    final zones = snap == null ? null : zonesFor(snap, settings, chosen);
    final z = mainZone(session);
    final base = opts.of(Intensity.planned).session;

    return Scaffold(
      appBar: AppBar(title: const Text('Start cardio'), leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => context.pop())),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(sessionTitle(session), key: const ValueKey('prep-title'), style: AppType.titleL),
              const SizedBox(height: 4),
              Text(sessionInstruction(session), key: const ValueKey('prep-instruction')),
              if (ref.watch(doItTodayWarningProvider(draft)) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.warning),
                    const SizedBox(width: 8),
                    Expanded(child: Text(ref.watch(doItTodayWarningProvider(draft))!, key: const ValueKey('prep-do-it-warning'), style: const TextStyle(color: AppColors.warning, fontSize: 13))),
                  ]),
                ),
              const SectionHeader('How hard'),
              _OptionCards(
                options: opts,
                selected: kind,
                base: base,
                onSelect: (k) => setState(() => _kind = k),
              ),
              if (selected.warning != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.warning),
                    const SizedBox(width: 8),
                    Expanded(child: Text(selected.warning!, key: const ValueKey('prep-warning'), style: const TextStyle(color: AppColors.warning, fontSize: 13))),
                  ]),
                ),
              const SectionHeader('Where'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in machines)
                  SChip(key: ValueKey('prep-m-${m.name}'), label: Text(m.label), selected: chosen == m, onSelected: (_) => setState(() => _choice = m)),
              ]),
              if (conversionNote(base.modality, chosen) != null)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(conversionNote(base.modality, chosen)!, key: const ValueKey('prep-conversion-note'), style: const TextStyle(color: AppColors.accent))),
              if (session.type != selected.session.type || chosen != selected.session.modality && session.type != base.type)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text('Same total time and effort: ${sessionTitle(session)}.', key: const ValueKey('prep-converted'), style: const TextStyle(fontSize: 13, color: AppColors.textSecondary))),
              const SectionHeader('What the Watch gets'),
              GameCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(zones == null ? '…' : howHard(session, zones), key: const ValueKey('prep-hard')),
                  if (option.rangeBias > 0 && zones != null) ...[
                    const SizedBox(height: 6),
                    Text('Heart-rate alert: ${(zones.zone(z).low + (zones.zone(z).high - zones.zone(z).low) * option.rangeBias).round()}–${zones.zone(z).high} bpm (the upper half of the zone).', key: const ValueKey('prep-bias'), style: const TextStyle(color: AppColors.textSecondary)),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Spotter sends this as the workout "${workoutNameFor(session)}". You start and end it in the Workout app on your Watch; Spotter finds it in Health afterwards.',
                    key: const ValueKey('prep-watch-note'),
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SButton(
                key: const ValueKey('prep-watch'),
                label: 'Send to Watch',
                icon: Icons.watch_rounded,
                expand: true,
                busy: _starting,
                onPressed: _starting || zones == null ? null : () => _send(draft, option, zones, kind),
              ),
              const SizedBox(height: 6),
              SButton(
                key: const ValueKey('prep-phone'),
                label: 'Follow along on phone · ${session.minutes} min',
                variant: SButtonVariant.secondary,
                expand: true,
                compact: true,
                onPressed: _starting ? null : () => _followOnPhone(option, kind),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Asks once, with a short explanation first, then sends. Whatever happens, the session screen opens: it shows the status and the recipe.
  Future<void> _send(ScheduledSession draft, IntensityOption option, HrZones zones, Intensity kind) async {
    final actions = ref.read(cardioSendActionsProvider);
    setState(() => _starting = true);
    try {
      await ref.read(databaseProvider).putSetting(_choiceKey(draft.session), kind.name);
      if (await actions.authorizationState() == 'notDetermined') {
        if (!mounted) return;
        final go = await showAppDialog<bool>(
          context: context,
          builder: (ctx) => AppDialog(
            stacked: true,
            title: 'Send workouts to your Watch?',
            message: 'Spotter builds each session as a workout (steps, times and heart-rate ranges) and puts it in the Workout app on your Apple Watch. iOS asks you once. Spotter never starts or records anything on its own.',
            actions: [
              SButton(key: const ValueKey('prep-auth-continue'), label: 'Continue', onPressed: () => Navigator.pop(ctx, true)),
              SButton(key: const ValueKey('prep-auth-cancel'), label: 'Not now', variant: SButtonVariant.text, onPressed: () => Navigator.pop(ctx, false)),
            ],
          ),
        );
        if (go != true) return;
        await actions.requestAuthorization();
      }
      final r = await actions.send(draft, option, zones);
      if (mounted) context.pushReplacement(Routes.cardioSession(r.id));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _followOnPhone(IntensityOption option, Intensity kind) async {
    setState(() => _starting = true);
    await ref.read(databaseProvider).putSetting(_choiceKey(ref.read(cardioDraftProvider)!.session), kind.name);
    final id = await ref.read(cardioFollowActionsProvider).start(option.session, option);
    if (mounted) context.pushReplacement(Routes.cardioFollow(id));
  }
}

/// The option cards: side by side on wide screens, stacked on a phone.
class _OptionCards extends StatelessWidget {
  const _OptionCards({required this.options, required this.selected, required this.base, required this.onSelect});
  final IntensityOptions options;
  final Intensity selected;
  final PlannedSession base;
  final ValueChanged<Intensity> onSelect;

  @override
  Widget build(BuildContext context) {
    final cards = [
      for (final o in options.options)
        _OptionCard(option: o, selected: o.kind == selected, recommended: o.kind == options.defaultKind && options.options.length > 1, onTap: () => onSelect(o.kind)),
    ];
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= 620) {
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: cards[i])],
          ]),
        );
      }
      return Column(children: [for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: 10), cards[i]]]);
    });
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.option, required this.selected, required this.recommended, required this.onTap});
  final IntensityOption option;
  final bool selected;
  final bool recommended;
  final VoidCallback onTap;

  String get _load => option.loadPct == 0 ? 'Load as planned' : 'Load ${option.loadPct > 0 ? '+' : ''}${option.loadPct}%';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final accent = option.kind == Intensity.push ? AppColors.warning : AppColors.primary;
    return Semantics(
      selected: selected,
      button: true,
      label: '${option.label}, ${option.minutes} minutes, $_load',
      child: GestureDetector(
        key: ValueKey('prep-opt-${option.kind.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.10) : t.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? accent : t.hairline, width: selected ? 1.6 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(option.label, style: AppType.title)),
              if (recommended) Text('Suggested', style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700)),
              if (selected) Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.check_circle_rounded, color: accent, size: 20)),
            ]),
            const SizedBox(height: 4),
            Text(option.description, key: ValueKey('prep-opt-${option.kind.name}-desc'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(_load, key: ValueKey('prep-opt-${option.kind.name}-load'), style: TextStyle(color: option.loadPct > 0 ? AppColors.warning : AppColors.textSecondary, fontSize: 13)),
            if (option.why != null) ...[
              const SizedBox(height: 6),
              Text(option.why!, key: ValueKey('prep-opt-${option.kind.name}-why'), style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            ],
            if (option.kind == Intensity.push || option.loadPct != 0) ...[
              const SizedBox(height: 4),
              Text('Week: ${option.weekLoad.round()} load', key: ValueKey('prep-opt-${option.kind.name}-week'), style: const TextStyle(color: AppColors.textTertiary, fontSize: 12)),
            ],
          ]),
        ),
      ),
    );
  }
}
