import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/platform/platform_words.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/game_ui.dart' show SkeletonList;
import '../../../router.dart';
import '../../watch/data/watch_sync.dart' show watchStatusProvider;
import '../data/cardio_live.dart';
import '../data/cardio_plan.dart';
import '../data/health_access.dart';
import '../domain/cardio_run.dart';
import '../domain/conversion.dart';
import '../domain/intensity_options.dart';
import '../domain/modality.dart';
import '../domain/plan_models.dart';
import '../domain/session_text.dart';
import 'run_widgets.dart';

/// Before a session: what it is, on what, how hard, and one Start. [planKey] null: an easy session outside the plan.
class CardioPrepScreen extends ConsumerStatefulWidget {
  const CardioPrepScreen({super.key, this.planKey});
  final String? planKey;

  static const minutes = [20, 30, 45, 60];

  @override
  ConsumerState<CardioPrepScreen> createState() => _CardioPrepScreenState();
}

class _CardioPrepScreenState extends ConsumerState<CardioPrepScreen> {
  static const _kMachine = 'cardio_last_machine';
  CardioModality? _machine;
  Intensity? _kind;
  int _minutes = 30;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    if (widget.planKey == null) {
      ref.read(databaseProvider).getSetting(_kMachine).then((v) {
        if (mounted && _machine == null) setState(() => _machine = CardioModality.fromName(v));
      });
    }
  }

  Future<void> _start(PlannedSession session, IntensityOption? option) async {
    if (_starting) return;
    final messenger = ScaffoldMessenger.of(context);
    if (await ref.read(sessionRepositoryProvider).activeSession() != null) {
      messenger.showSnackBar(const SnackBar(content: Text('Finish the workout you are in first.')));
      return;
    }
    setState(() => _starting = true);
    // The first time: may Spotter save workouts to Health?
    await ref.read(cardioHealthAccessProvider).ensure();
    if (widget.planKey == null) await ref.read(databaseProvider).putSetting(_kMachine, session.modality.name);
    await ref.read(cardioRunnerProvider).start(session, key: widget.planKey, option: option?.kind, bias: option?.rangeBias ?? 0);
    Haptics.success();
    if (mounted) context.pushReplacement(Routes.cardioLive);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, key = widget.planKey;
    final options = key == null ? null : ref.watch(intensityOptionsProvider(key));
    final spec = ref.watch(cardioPlanSpecProvider).value;
    if (key != null && options == null) {
      return Scaffold(appBar: AppBar(), body: const SkeletonList());
    }
    final base = options?.of(_kind ?? options.defaultKind);
    final machines = key != null && spec != null ? modalityOptions(spec.questionnaire) : CardioModality.values;
    final machine = _machine ?? base?.session.modality ?? CardioModality.treadmill;
    final session = base == null ? easySession(_minutes, machine) : convertSession(base.session, machine);
    final zones = ref.watch(bodyZonesProvider).of(machine), steps = runSteps(session, zones, bias: base?.rangeBias ?? 0);
    final watch = ref.watch(watchStatusProvider.select((s) => s.installed));
    final legs = key == null || session.isHard == false ? null : ref.watch(cardioTodayProvider).legNote;
    return Scaffold(
      appBar: AppBar(title: Text(key == null ? 'Easy cardio' : 'Today’s session')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
              Text(sessionTitle(session), key: const ValueKey('prep-title'), style: AppType.titleL.copyWith(fontSize: 28)),
              const SizedBox(height: 6),
              Text(sessionInstruction(session), key: const ValueKey('prep-what'), style: AppType.body.copyWith(color: t.textSecondary)),
              const SizedBox(height: 16),
              SCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SessionShape(steps: steps, height: 72),
                  const SizedBox(height: 14),
                  Row(children: [
                    Container(width: 12, height: 12, decoration: BoxDecoration(color: AppColors.zone(mainZone(session)), shape: BoxShape.circle)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(howHard(session, zones), key: const ValueKey('prep-hard'), style: AppType.body)),
                  ]),
                ]),
              ),
              if (key == null) ...[
                const SectionTitle('How long?'),
                const SizedBox(height: 10),
                SSegmented<int>(
                  segments: [for (final m in CardioPrepScreen.minutes) SSegment(m, '$m min', key: ValueKey('prep-min-$m'))],
                  selected: _minutes,
                  onChanged: (m) => setState(() => _minutes = m),
                ),
              ],
              if (machines.length > 1) ...[
                const SectionTitle('On what?'),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in machines)
                    SChip(key: ValueKey('prep-machine-${m.name}'), avatar: Icon(machineIcon(m)), label: Text(m.label), selected: machine == m, onSelected: (_) => setState(() => _machine = m)),
                ]),
              ],
              if (options != null) ...[
                const SectionTitle('How hard today?'),
                const SizedBox(height: 10),
                for (final o in options.options)
                  if (!(o.kind == Intensity.push && o.capped))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SOptionRow(
                        key: ValueKey('prep-${o.kind.name}'),
                        title: switch (o.kind) { Intensity.planned => 'As planned', Intensity.optimized => 'Eased for today', Intensity.push => 'A bit more' },
                        subtitle: '${o.minutes} min. ${o.kind == Intensity.planned ? (options.merged ? 'What the plan has for this day.' : 'Without the changes below.') : [o.why, if (_kind == o.kind) o.warning].nonNulls.join(' ')}',
                        selected: base!.kind == o.kind,
                        onTap: () => setState(() => _kind = o.kind),
                      ),
                    ),
              ],
              if (legs != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(legs, key: const ValueKey('prep-legs'), style: AppType.bodyS.copyWith(color: AppColors.ink(AppColors.warning, on: AppColors.background)))),
              if (key != null) ...[
                const SectionTitle('Why this one'),
                Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text(session.why, key: const ValueKey('prep-why'), style: AppType.bodyS.copyWith(color: t.textSecondary))),
              ],
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.watch_rounded, size: 16, color: watch ? AppColors.primary : t.textTertiary),
                const SizedBox(width: 6),
                Flexible(child: Text(watch ? 'Starts on your ${PlatformWords.watch} too' : 'Works without a watch, by feel', key: const ValueKey('prep-watch'), style: AppType.bodyS.copyWith(color: t.textSecondary))),
              ]),
              const SizedBox(height: 10),
              SButton(key: const ValueKey('prep-start'), label: 'Start', icon: Icons.play_arrow_rounded, busy: _starting, onPressed: () => _start(session, base)),
            ]),
          ),
        ]),
      ),
    );
  }
}
