import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../application/companion_controller.dart';
import '../data/voice.dart';
import '../domain/companion.dart';
import '../rig/mascot_pose.dart';
import '../rig/mascot_view.dart';

/// Settings → Spotter: on/off, character, frequency, voice (on, speaker, which voice, volume) and the workout mute.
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
                key: const ValueKey('spotter-voice'),
                secondary: Icon(s.voiceOn ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: s.voiceOn ? t.mint : t.textSecondary),
                title: const Text('Sound'),
                subtitle: Text(s.voiceOn
                    ? 'Spotter talks in your headphones or AirPods. Your music dips under it, then comes back.'
                    : 'Off: Spotter only shows its lines on screen, never a sound.'),
                value: s.voiceOn,
                onChanged: ctrl.setVoiceOn,
              ),
              if (s.voiceOn) ...[
                SwitchListTile(
                  key: const ValueKey('spotter-speaker'),
                  title: const Text('Speak through the phone speaker'),
                  subtitle: const Text('Off: without headphones, Spotter shows its line and taps you instead. The silent switch mutes it.'),
                  value: s.speakerAllowed,
                  onChanged: s.voiceOn ? ctrl.setSpeakerAllowed : null,
                ),
                ListTile(
                  key: const ValueKey('spotter-voice-choice'),
                  enabled: s.voiceOn,
                  title: const Text('Voice choice'),
                  subtitle: _VoiceName(id: s.voiceId),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickVoice(context, ref),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                  child: Row(children: [
                    Icon(Icons.volume_down_rounded, color: t.textSecondary, size: 20),
                    Expanded(
                      child: Slider(
                        key: const ValueKey('spotter-volume'),
                        value: s.volume,
                        min: 0.1,
                        max: 1,
                        onChanged: s.voiceOn ? (v) => ctrl.setVolume(v) : null,
                      ),
                    ),
                    Icon(Icons.volume_up_rounded, color: t.textSecondary, size: 20),
                  ]),
                ),
              ],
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

  Future<void> _pickVoice(BuildContext context, WidgetRef ref) => showAppSheet<void>(
        context: context,
        useSafeArea: true,
        builder: (_) => const _VoiceSheet(),
      );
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

class _VoiceName extends ConsumerWidget {
  const _VoiceName({required this.id});
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voices = ref.watch(_voicesProvider).value ?? const [];
    final v = voices.where((v) => v.id == id).firstOrNull;
    if (v != null) return Text([v.name, v.qualityLabel].where((x) => x.isNotEmpty).join(' · '));
    final best = voices.firstOrNull;
    return Text(best == null ? 'Automatic: the best English voice installed' : 'Automatic: ${best.name}${best.quality > 0 ? ' · ${best.qualityLabel}' : ''}');
  }
}

final _voicesProvider = FutureProvider.autoDispose<List<VoiceInfo>>((ref) => ref.watch(voiceServiceProvider).voices());

class _VoiceSheet extends ConsumerWidget {
  const _VoiceSheet();

  Future<void> _preview(WidgetRef ref, String? id) async {
    final voice = ref.read(voiceServiceProvider);
    final s = ref.read(currentCompanionSettingsProvider);
    // A preview is asked for: it plays through the speaker too, unless headphones are in.
    final route = await voice.headphonesConnected() ? VoiceRoute.headphones : VoiceRoute.speaker;
    await voice.speak("Hey, I'm Spotter. Last time 75 by 4. One more rep beats it.",
        tone: CompanionTone.focused, route: route, voiceId: id, volume: s.volume);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final s = ref.watch(currentCompanionSettingsProvider);
    final ctrl = ref.read(companionSettingsControllerProvider);
    final voices = ref.watch(_voicesProvider);
    Widget row(String? id, String title, String? subtitle) => ListTile(
          key: ValueKey('voice-${id ?? 'auto'}'),
          leading: Icon(s.voiceId == id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: s.voiceId == id ? t.mint : t.textSecondary),
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: IconButton(
            key: ValueKey('voice-preview-${id ?? 'auto'}'),
            tooltip: 'Preview',
            icon: const Icon(Icons.play_circle_outline_rounded),
            onPressed: () => _preview(ref, id),
          ),
          onTap: () => ctrl.setVoiceId(id),
        );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scroll) => ListView(controller: scroll, padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 4), child: Text('Spotter\'s voice', style: t.titleL)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Text(
            'Want a richer voice? On your iPhone open Settings → Accessibility → Spoken Content → Voices → English, '
            'pick a voice marked Enhanced or Premium and download it. It shows up here.',
            style: t.bodyS.copyWith(color: t.textSecondary),
          ),
        ),
        row(null, 'Automatic', 'The best English voice installed'),
        ...switch (voices) {
          AsyncData(:final value) => [for (final v in value) row(v.id, v.name, [v.language, v.qualityLabel].where((x) => x.isNotEmpty).join(' · '))],
          AsyncError() => [const ListTile(title: Text('Voices unavailable'))],
          _ => [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))],
        },
      ]),
    );
  }
}
