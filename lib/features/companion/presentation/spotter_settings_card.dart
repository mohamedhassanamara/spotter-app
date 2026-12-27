import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../application/companion_controller.dart';
import '../domain/companion.dart';
import '../rig/mascot_pose.dart';
import '../rig/mascot_view.dart';

/// Settings → Spotter: on/off, character, frequency and the workout mute. Spotter's lines are text only (no voice).
class SpotterSettingsCard extends ConsumerWidget {
  const SpotterSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final s = ref.watch(currentCompanionSettingsProvider);
    final ctrl = ref.read(companionSettingsControllerProvider);
    final session = ref.watch(activeSessionProvider).value;
    final dim = !s.enabled;

    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        SwitchListTile(
          key: const ValueKey('spotter-enabled'),
          title: const Text('Spotter'),
          subtitle: const Text('Your coach: reacts to your sets, cheers your PRs, keeps the ego in check'),
          value: s.enabled,
          onChanged: ctrl.setEnabled,
        ),
        AnimatedOpacity(
          duration: motion(context, Motion.fast),
          opacity: dim ? 0.4 : 1,
          child: IgnorePointer(
            ignoring: dim,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text('CHARACTER', style: t.label),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  for (final c in MascotConcept.values)
                    Expanded(
                      child: _CharacterTile(concept: c, selected: s.character == c, onTap: () => ctrl.setCharacter(c)),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text('HOW CHATTY', style: t.label),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SSegmented<CompanionFrequency>(
                  key: const ValueKey('spotter-frequency'),
                  segments: [for (final f in CompanionFrequency.values) SSegment(f, f.label, key: ValueKey('spotter-frequency-${f.name}'))],
                  selected: s.frequency,
                  onChanged: ctrl.setFrequency,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                child: Text(s.frequency.blurb, style: t.caption.copyWith(color: t.textSecondary)),
              ),
              SwitchListTile(
                key: const ValueKey('spotter-mute-workout'),
                title: const Text('Mute during this workout'),
                subtitle: Text(session == null ? 'Start a workout first. Tip: long-press Spotter in the logger.' : 'Back on its own next workout'),
                value: s.mutedFor(session?.session.id),
                onChanged: session == null ? null : (v) => ctrl.setMutedSession(v ? session.session.id : null),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _CharacterTile extends StatelessWidget {
  const _CharacterTile({required this.concept, required this.selected, required this.onTap});
  final MascotConcept concept;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: '${concept.label} character',
      child: Pressable(
        key: ValueKey('spotter-character-${concept.name}'),
        onTap: () {
          Haptics.select();
          onTap();
        },
        child: AnimatedContainer(
          duration: motion(context, Motion.fast),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: BorderRadius.circular(t.chipRadius),
            border: Border.all(color: selected ? t.mint : t.hairline, width: selected ? 2 : 1),
          ),
          child: Column(children: [
            MascotView(concept: concept, state: selected ? MascotState.waving : MascotState.idle, size: 64, animate: selected),
            const SizedBox(height: 2),
            Text(concept.label, style: t.bodyS.copyWith(color: selected ? t.text : t.textSecondary, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}
