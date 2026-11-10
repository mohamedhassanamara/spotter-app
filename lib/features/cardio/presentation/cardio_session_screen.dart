import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_send.dart';
import '../data/cardio_session_repository.dart';
import '../data/cardio_zones.dart';
import '../data/cardio_providers.dart';
import '../domain/custom_workout.dart';
import '../domain/modality.dart';
import '../domain/session_recipe.dart';
import '../domain/session_text.dart';

/// A session in progress: sent to the Watch (steps and where to find it) or not (the reason and the recipe to create it by hand). Either way
/// the person records it in Apple's Workout app and comes back with "I finished, find my workout".
class CardioSessionScreen extends ConsumerStatefulWidget {
  const CardioSessionScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<CardioSessionScreen> createState() => _CardioSessionScreenState();
}

class _CardioSessionScreenState extends ConsumerState<CardioSessionScreen> {
  CardioRecord? _rec;
  var _loaded = false;
  var _steps = false;
  var _startedNow = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rec = await ref.read(cardioSessionRepositoryProvider).byId(widget.id);
    final started = await ref.read(cardioSendActionsProvider).startedNow(widget.id);
    if (!mounted) return;
    setState(() {
      _rec = rec;
      _startedNow = started != null;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rec = _rec;
    if (!_loaded || rec == null) {
      return Scaffold(appBar: AppBar(title: const Text('Session')), body: Center(child: _loaded ? const Text('This session is gone.') : const CircularProgressIndicator()));
    }
    final status = ref.watch(sendStatusProvider(widget.id)).value ?? const SendStatus('none');
    final snap = ref.watch(cardioSnapshotProvider).value;
    final zones = snap == null ? null : zonesFor(snap, ref.watch(currentCardioSettingsProvider), rec.modality);
    final workout = zones == null ? null : buildCustomWorkout(rec.planned, zones, rangeBias: rec.rangeBias);
    final lines = workout == null ? const <String>[] : recipeLines(workout);
    final name = workoutNameFor(rec.planned);
    final showRecipe = status.failed || _steps;

    return Scaffold(
      appBar: AppBar(title: const Text('Session in progress'), leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => context.go(Routes.cardio))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(sessionTitle(rec.planned), key: const ValueKey('session-title'), style: AppType.titleL),
              const SizedBox(height: 2),
              Text('${rec.intensity?.label ?? 'Planned'} · ${rec.modality.label}', style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              _StatusCard(status: status, name: name),
              if (workout != null) ...[
                SectionHeader(showRecipe && status.failed ? 'Create this workout' : 'Steps'),
                if (showRecipe || status.sent) _Recipe(workout: workout, lines: lines, machine: rec.modality, level: levelHint(rec.planned, rec.modality), expandedGuide: status.failed),
              ],
              if (status.sent && !_steps) ...[
                const SizedBox(height: 8),
                Center(child: SButton(key: const ValueKey('session-view-steps'), label: 'View steps', variant: SButtonVariant.text, onPressed: () => setState(() => _steps = true))),
              ],
              const SectionHeader('Other ways'),
              SButton(key: const ValueKey('session-phone'), label: 'Follow along on phone', variant: SButtonVariant.secondary, expand: true, compact: true, onPressed: () => context.push(Routes.cardioFollow(rec.row.id))),
              const SizedBox(height: 8),
              SButton(key: const ValueKey('session-cancel'), label: 'Cancel this session', variant: SButtonVariant.text, expand: true, compact: true, onPressed: () => _cancel(rec)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (!_startedNow && status.failed) ...[
                SButton(
                  key: const ValueKey('session-starting'),
                  label: "I'm starting it now",
                  variant: SButtonVariant.secondary,
                  expand: true,
                  onPressed: () async {
                    await ref.read(cardioSendActionsProvider).startingNow(widget.id);
                    if (mounted) setState(() => _startedNow = true);
                  },
                ),
                const SizedBox(height: 6),
              ],
              SButton(key: const ValueKey('session-find'), label: 'I finished, find my workout', icon: Icons.search_rounded, expand: true, onPressed: () => context.push(Routes.cardioFind(rec.row.id))),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _cancel(CardioRecord rec) async {
    await ref.read(cardioSendActionsProvider).cancel(rec);
    if (mounted) context.go(Routes.cardio);
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status, required this.name});
  final SendStatus status;
  final String name;

  @override
  Widget build(BuildContext context) {
    if (status.failed) {
      return GameCard(
        key: const ValueKey('session-status-failed'),
        accent: AppColors.warning,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Not sent to your Watch', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(status.message ?? 'The Watch did not take the workout.', key: const ValueKey('session-fail-reason')),
          const SizedBox(height: 8),
          const Text(
            'You can still do this session: create the workout by hand with the steps below, record it in the Workout app, then tap "I finished, find my workout".',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ]),
      );
    }
    if (status.sent) {
      return GameCard(
        key: const ValueKey('session-status-sent'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20), SizedBox(width: 8), Text('Sent to your Watch', style: TextStyle(fontWeight: FontWeight.w800))]),
          const SizedBox(height: 6),
          Text('Open Workout on your Watch, find "$name" and start it. End it there. Spotter finds it afterwards.', key: const ValueKey('session-sent-how')),
          const SizedBox(height: 6),
          const Text('Not sure where it is? The iPhone\'s Fitness app may list it too. Spotter cannot see this from the phone, so if you do not find it, use the steps below.', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ]),
      );
    }
    return const GameCard(
      key: ValueKey('session-status-none'),
      child: Text('Not sent to the Watch. Record the session in the Workout app yourself, or follow along on the phone.'),
    );
  }
}

class _Recipe extends StatelessWidget {
  const _Recipe({required this.workout, required this.lines, required this.machine, required this.level, required this.expandedGuide});
  final CustomWorkout workout;
  final List<String> lines;
  final CardioModality machine;
  final String? level;
  final bool expandedGuide;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const ValueKey('session-recipe'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Workout name: ${workout.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
        Text('Workout type: ${appleWorkoutType(machine)}', key: const ValueKey('recipe-type')),
        const SizedBox(height: 10),
        for (var i = 0, n = 0; i < lines.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: lines[i].startsWith('×')
                ? Text('   ${lines[i]}', key: ValueKey('recipe-step-$i'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primary))
                : Text('${++n}. ${lines[i]}', key: ValueKey('recipe-step-$i'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          ),
        if (level != null) Text(level!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        const SizedBox(height: 8),
        SButton(
          key: const ValueKey('recipe-copy'),
          label: 'Copy as text',
          icon: Icons.copy_rounded,
          variant: SButtonVariant.secondary,
          compact: true,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: recipeText(workout, machine, level: level)));
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied')));
          },
        ),
        ExpansionTile(
          key: const ValueKey('recipe-guide'),
          tilePadding: EdgeInsets.zero,
          initiallyExpanded: false,
          title: const Text('How to create it'),
          children: const [
            Text(
              'In the Workout app on your Apple Watch, you can build a custom workout of your own: choose the workout type above, add a warm-up, then the work and recovery steps with the times, and a cool-down. Where a step has a heart-rate target, set it to the range in the list. The exact menus differ by watchOS version, so look for the option to create a custom workout in the Workout app. If you would rather not build it, record the session as a normal workout of that type and follow the list above.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ]),
    );
  }
}
