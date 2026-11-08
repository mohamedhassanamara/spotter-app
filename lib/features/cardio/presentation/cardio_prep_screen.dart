import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_plan_repository.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_zones.dart';
import '../data/live_session_controller.dart';
import '../data/watch_session_controller.dart';
import '../data/workoutkit_manager.dart';
import '../domain/conversion.dart';
import '../domain/modality.dart';
import '../domain/plan_models.dart';
import '../domain/session_text.dart';

/// Before every session: pick the machine (the goal stays the same), see how hard to go in bpm, and choose how to be guided.
class CardioPrepScreen extends ConsumerStatefulWidget {
  const CardioPrepScreen({super.key});

  @override
  ConsumerState<CardioPrepScreen> createState() => _CardioPrepScreenState();
}

class _CardioPrepScreenState extends ConsumerState<CardioPrepScreen> {
  CardioModality? _choice;
  String? _watchStatus;
  var _starting = false;

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(cardioDraftProvider);
    final spec = ref.watch(cardioPlanSpecProvider).value;
    final snap = ref.watch(cardioSnapshotProvider).value;
    final settings = ref.watch(currentCardioSettingsProvider);
    if (draft == null || spec == null) {
      return Scaffold(appBar: AppBar(title: const Text('Start cardio')), body: const Center(child: Text('Pick a session on the Cardio tab.')));
    }
    final options = modalityOptions(spec.questionnaire);
    final planned = draft.session;
    final chosen = _choice ?? (options.contains(planned.modality) ? planned.modality : (options.isEmpty ? planned.modality : options.first));
    final session = convertSession(planned, chosen);
    final zones = snap == null ? null : zonesFor(snap, settings, chosen);
    final table = ref.watch(levelTableProvider);
    final suggestion = zones == null || chosen.isRunning ? null : table.suggestLevel(chosen, mainZone(session), zones);
    final hasLevels = chosen == CardioModality.bike || chosen == CardioModality.stairMachine || chosen == CardioModality.elliptical;
    final z = mainZone(session);

    return Scaffold(
      appBar: AppBar(title: const Text('Start cardio'), leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => context.pop())),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(sessionTitle(session), key: const ValueKey('prep-title'), style: AppType.titleL),
              const SizedBox(height: 4),
              Text(sessionInstruction(session), key: const ValueKey('prep-instruction')),
              const SizedBox(height: 8),
              if (draft.reason != null) Text(draft.reason!, style: const TextStyle(color: AppColors.warning, fontSize: 13)),
              const SectionHeader('Where'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in options)
                  SChip(key: ValueKey('prep-m-${m.name}'), label: Text(m.label), selected: chosen == m, onSelected: (_) => setState(() => _choice = m)),
              ]),
              if (conversionNote(planned.modality, chosen) != null)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(conversionNote(planned.modality, chosen)!, key: const ValueKey('prep-conversion-note'), style: const TextStyle(color: AppColors.accent))),
              if (session.type != planned.type)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text('Same total time and effort: ${sessionTitle(session)}.', key: const ValueKey('prep-converted'), style: const TextStyle(fontSize: 13, color: AppColors.textSecondary))),
              const SectionHeader('How hard'),
              GameCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(zones == null ? '…' : howHard(session, zones), key: const ValueKey('prep-hard')),
                  if (hasLevels && !session.isSprint) ...[
                    const SizedBox(height: 8),
                    Text(zones == null ? '' : 'Adjust the level until your heart rate is in ${zoneLabel(z, zones)}.', key: const ValueKey('prep-level-hint'), style: const TextStyle(color: AppColors.textSecondary)),
                  ],
                  if (suggestion != null) ...[
                    const SizedBox(height: 6),
                    Text(suggestion.text, key: const ValueKey('prep-suggestion'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                  if (chosen.isRunning && !session.isSprint) ...[
                    const SizedBox(height: 6),
                    const Text('If your heart rate goes above the range, walk until it drops back.', style: TextStyle(color: AppColors.textSecondary)),
                  ],
                ]),
              ),
              const SectionHeader('Guidance'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  SwitchListTile(
                    key: const ValueKey('prep-watch'),
                    title: const Text('Apple Watch (recommended)'),
                    subtitle: Text(_watchStatus ?? 'Starts on your Watch by itself (Spotter Watch app) with live heart rate here; without the app it is sent to the Workout app.'),
                    value: settings.useWatch,
                    onChanged: (v) async {
                      await ref.read(cardioSettingsControllerProvider).setUseWatch(v);
                      if (v) {
                        final watch = ref.read(watchSessionServiceProvider);
                        final status = await watch.status();
                        if (status.appInstalled) {
                          await watch.authorize();
                          if (mounted) setState(() => _watchStatus = 'Spotter Watch app found: it starts on your Watch when you tap Start, and heart rate shows live here.');
                        } else {
                          final state = await ref.read(workoutKitServiceProvider).authorize();
                          if (mounted) setState(() => _watchStatus = state == 'authorized' ? 'Ready: the session goes to your Watch\'s Workout app (install the Spotter Watch app on the Watch for automatic start).' : 'Watch workouts are not available here (needs a paired Apple Watch). The phone screen guides you.');
                        }
                      }
                    },
                  ),
                  SwitchListTile(key: const ValueKey('prep-sound'), title: const Text('Sound cues'), value: settings.cueSound, onChanged: (v) => ref.read(cardioSettingsControllerProvider).setCueSound(v)),
                  SwitchListTile(key: const ValueKey('prep-haptics'), title: const Text('Haptics'), value: settings.cueHaptics, onChanged: (v) => ref.read(cardioSettingsControllerProvider).setCueHaptics(v)),
                ]),
              ),
              const Padding(padding: EdgeInsets.only(top: 8), child: Text('The phone screen works on its own with timers; heart rate shows when Health has it.', style: TextStyle(fontSize: 12, color: AppColors.textTertiary))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('prep-start'),
                onPressed: _starting || zones == null ? null : () => _start(session, chosen),
                child: Text('Start · ${session.minutes} min'),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _start(PlannedSession session, CardioModality chosen) async {
    setState(() => _starting = true);
    final snap = await ref.read(cardioSnapshotProvider.future);
    final settings = ref.read(currentCardioSettingsProvider);
    final zones = zonesFor(snap, settings, chosen);
    // The Spotter Watch app when it is installed (it starts by itself); WorkoutKit only as the fallback, once per session.
    var watchApp = false;
    if (settings.useWatch) {
      watchApp = (await ref.read(watchSessionServiceProvider).status()).appInstalled;
      if (!watchApp) await ref.read(workoutKitManagerProvider).scheduleOnce(session, zones, ref.read(clockProvider)());
    }
    await ref.read(liveSessionProvider.notifier).start(session, zones, watch: settings.useWatch);
    if (watchApp) {
      final live = ref.read(liveSessionProvider)!;
      final watch = ref.read(watchSessionProvider.notifier);
      await watch.begin(sid: watch.sidFor(session.key, live.startedAt), session: session, zones: zones);
    }
    if (mounted) context.pushReplacement(Routes.cardioSession);
  }
}
