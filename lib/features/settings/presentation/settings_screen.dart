import '../../../core/sounds.dart';
import '../../../core/domain/weight_step.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../app_providers.dart';
import '../../gamification/domain/streaks.dart';
import '../../../core/domain/training.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../export/data/export_service.dart';
import '../../program/data/program_repository.dart';
import '../../cardio/data/health_access.dart';
import '../../companion/presentation/spotter_settings_card.dart';
import '../../store/presentation/appearance_card.dart';
import 'cardio_settings_card.dart';
import 'gym_equipment_card.dart';
import '../../../core/platform/platform_words.dart';
import '../../../core/content.dart';
import '../../../core/version.dart';

/// Settings: one short list. Everything longer than a switch lives a page deeper ([SettingsPage]).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final s = ref.watch(currentSettingsProvider);
    final gym = ref.watch(healthSyncProvider);
    Widget row(SettingsPlace p, {String? detail}) => PlainRow(
          key: ValueKey('settings-${p.name}'),
          onTap: () => context.push(Routes.settingsPage(p)),
          leading: Icon(p.icon, color: t.textSecondary),
          leadingWidth: 42,
          title: p.title,
          detail: detail ?? p.detail,
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 40 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text('Weights in', style: AppType.label.copyWith(color: t.textSecondary)),
          const SizedBox(height: 8),
          SSegmented<WeightUnit>(
            key: const ValueKey('settings-unit'),
            segments: const [
              SSegment(WeightUnit.kg, 'Kilos', key: ValueKey('unit-kg')),
              SSegment(WeightUnit.lb, 'Pounds', key: ValueKey('unit-lb')),
            ],
            selected: s.weightUnit,
            onChanged: ref.read(settingsControllerProvider).setWeightUnit,
          ),
          const SectionHeader('Training'),
          Rows(children: [row(SettingsPlace.training), row(SettingsPlace.gym), row(SettingsPlace.heart)]),
          const SectionHeader('The app'),
          Rows(children: [
            row(SettingsPlace.look),
            row(SettingsPlace.spotter),
            row(SettingsPlace.reminders),
            row(SettingsPlace.health, detail: _syncText(gym)),
          ]),
          const SectionHeader('Your data'),
          Rows(children: [row(SettingsPlace.data), row(SettingsPlace.privacy)]),
          const SectionHeader('Help'),
          Rows(children: [
            PlainRow(
              key: const ValueKey('settings-feedback'),
              onTap: () => context.push(Routes.feedback),
              leading: Icon(Icons.chat_bubble_outline_rounded, color: t.textSecondary),
              leadingWidth: 42,
              title: 'Send feedback',
              detail: 'You see everything before it goes',
            ),
            row(SettingsPlace.about),
          ]),
          if (kDebugMode || kProfileMode) const _BuilderTools(),
        ],
      ),
    );
  }

  static String _syncText(HealthSyncState s) {
    if (s.syncing) return 'Reading…';
    if (s.error != null) return 'Could not be read last time';
    if (s.lastResult == null || s.lastSync == null) return 'Sleep, heart and bodyweight';
    return 'Read at ${DateFormat.Hm().format(s.lastSync!)}';
  }
}

/// The pages behind Settings.
enum SettingsPlace {
  training('Your sets', 'Reps, effort and rest for new exercises', Icons.fitness_center_rounded),
  gym('Your gym', 'Dumbbells, plates and machines', Icons.warehouse_outlined),
  heart('Your heart', 'Max heart rate and zones', Icons.monitor_heart_outlined),
  look('Look and sound', 'Colors, and the clank of a plate', Icons.palette_outlined),
  spotter('Spotter', 'Who it is and how much it says', Icons.sentiment_satisfied_alt_rounded),
  reminders('Reminders', 'Rest over, streak about to end', Icons.notifications_none_rounded),
  health('Health', 'Sleep, heart and bodyweight', Icons.favorite_border_rounded),
  data('Save and bring in', 'Export, import, streak from another app', Icons.import_export_rounded),
  privacy('Privacy', 'Everything stays on this phone', Icons.lock_outline_rounded),
  about('About', 'Version, credits and a word on health', Icons.info_outline_rounded);

  const SettingsPlace(this._title, this.detail, this.icon);
  final String _title, detail;
  final IconData icon;

  String get title => this == health ? PlatformWords.health : _title;
}

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key, required this.place});
  final SettingsPlace place;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(place.title)),
        body: ListView(
          key: ValueKey('settings-page-${place.name}'),
          padding: EdgeInsets.only(top: 4, bottom: 40 + MediaQuery.paddingOf(context).bottom),
          children: switch (place) {
            SettingsPlace.training => const [_TrainingRows()],
            SettingsPlace.gym => const [_Note('Spotter only suggests weights you can actually load.'), GymEquipmentCard()],
            SettingsPlace.heart => const [CardioSettingsCard()],
            SettingsPlace.look => const [Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: AppearanceCard()), _SoundRow()],
            SettingsPlace.spotter => const [SpotterSettingsCard()],
            SettingsPlace.reminders => const [_ReminderRows()],
            SettingsPlace.health => const [_HealthRows()],
            SettingsPlace.data => const [_DataRows()],
            SettingsPlace.privacy => const [_Privacy()],
            SettingsPlace.about => const [_About()],
          },
        ),
      );
}

const _valueStyle = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);

void _snack(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Text(text, style: AppType.body.copyWith(color: context.tokens.textSecondary)),
      );
}

/// What a new exercise in a routine starts with.
class _TrainingRows extends ConsumerWidget {
  const _TrainingRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentSettingsProvider);
    final ctrl = ref.read(settingsControllerProvider);
    return Column(children: [
      const _Note('What an exercise starts with when you add it to a routine. The ones you already have stay as they are.'),
      ListTile(
        title: const Text('Reps for big lifts'),
        subtitle: const Text('Squats, presses, rows'),
        trailing: RollingText('${s.compoundRange}', align: TextAlign.end, style: _valueStyle),
        onTap: () async {
          final r = await _editRange(context, 'Reps for big lifts', s.compoundRange);
          if (r != null) await ctrl.setCompoundRange(r);
        },
      ),
      ListTile(
        title: const Text('Reps for small lifts'),
        subtitle: const Text('Curls, raises, extensions'),
        trailing: RollingText('${s.isolationRange}', align: TextAlign.end, style: _valueStyle),
        onTap: () async {
          final r = await _editRange(context, 'Reps for small lifts', s.isolationRange);
          if (r != null) await ctrl.setIsolationRange(r);
        },
      ),
      _CounterTile(
        title: 'Reps left in the tank',
        subtitle: 'How far from failure a set should stop',
        value: '${s.defaultRir}',
        onMinus: s.defaultRir > 0 ? () => ctrl.setDefaultRir(s.defaultRir - 1) : null,
        onPlus: s.defaultRir < 5 ? () => ctrl.setDefaultRir(s.defaultRir + 1) : null,
      ),
      ListTile(
        title: const Text('Rest after big lifts'),
        trailing: RollingText(formatClock(Duration(seconds: s.defaultRestCompound)), align: TextAlign.end, style: _valueStyle),
        onTap: () async {
          final v = await promptNumber(context, title: 'Rest after big lifts', initial: s.defaultRestCompound.toDouble(), suffix: 's', decimal: false);
          if (v != null && v >= 15 && v <= 900) await ctrl.setRestCompound(v.round());
        },
      ),
      ListTile(
        title: const Text('Rest after small lifts'),
        trailing: RollingText(formatClock(Duration(seconds: s.defaultRestIsolation)), align: TextAlign.end, style: _valueStyle),
        onTap: () async {
          final v = await promptNumber(context, title: 'Rest after small lifts', initial: s.defaultRestIsolation.toDouble(), suffix: 's', decimal: false);
          if (v != null && v >= 15 && v <= 900) await ctrl.setRestIsolation(v.round());
        },
      ),
    ]);
  }
}

class _HealthRows extends ConsumerWidget {
  const _HealthRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final health = ref.watch(healthSourceProvider);
    final sync = ref.watch(healthSyncProvider);
    final ctrl = ref.read(settingsControllerProvider);
    return Column(children: [
      const _Note('Spotter reads your sleep, heart and bodyweight to tell how rested you are, and saves your workouts there. It all works without.'),
      ListTile(
        leading: Icon(Icons.favorite_rounded, color: health.isFake ? AppColors.warning : AppColors.danger),
        title: Text(health.name),
        subtitle: Swap(id: _syncText(sync), child: Text(_syncText(sync))),
        trailing: SizedBox.square(
          dimension: 22,
          child: Swap(id: sync.syncing, fill: true, child: sync.syncing ? const CircularProgressIndicator(strokeWidth: 2.5) : const SizedBox.expand()),
        ),
      ),
      ListTile(
        leading: const Icon(Icons.sync_rounded),
        title: const Text('Sync now'),
        onTap: sync.syncing ? null : () => ref.read(healthSyncProvider.notifier).sync(),
      ),
      ListTile(
        leading: const Icon(Icons.lock_open_rounded),
        title: const Text('Ask for access again'),
        subtitle: Text(PlatformWords.isAndroid
            ? 'If you denied access, change it in ${PlatformWords.reenableAccess}.'
            : 'If you said no before, turn it on in the Health app: Sharing, Apps, Spotter.'),
        onTap: () async {
          final ok = await ref.read(healthSourceProvider).requestPermissions();
          await ref.read(cardioHealthAccessProvider).ensure();
          await ctrl.setHealthRequested(true);
          await ref.read(healthSyncProvider.notifier).sync();
          if (context.mounted && !ok) {
            await showHealthHelp(context, ref,
                title: '${PlatformWords.health} did not answer',
                message: 'Spotter could not show the ${PlatformWords.health} permission sheet here. If you denied access before, turn it on again: ${PlatformWords.reenableAccess}. Spotter keeps working without it; readiness stays neutral.');
          }
        },
      ),
    ]);
  }

  static String _syncText(HealthSyncState s) {
    if (s.syncing) return 'Reading…';
    if (s.error != null) return 'It could not be read last time. Try again.';
    final r = s.lastResult;
    if (r == null || s.lastSync == null) return 'Not read yet since you opened the app';
    return 'Read at ${DateFormat.Hm().format(s.lastSync!)}. ${r.daysWithData} of the last ${r.days} days have data.';
  }
}

class _SoundRow extends ConsumerWidget {
  const _SoundRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
        key: const ValueKey('sounds'),
        title: const Text('Sounds'),
        subtitle: const Text('A plate for every set. Never when the phone is on silent.'),
        value: ref.watch(currentSettingsProvider.select((s) => s.sounds)),
        onChanged: (on) async {
          await ref.read(settingsControllerProvider).setSounds(on);
          Sounds.on = on;
          Sounds.plate();
        },
      );
}

class _ReminderRows extends ConsumerWidget {
  const _ReminderRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentSettingsProvider);
    return Column(children: [
      ListTile(
        key: const ValueKey('rest-alerts'),
        title: const Text('Rest is over'),
        subtitle: const Text('Tells you even when the phone is locked'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          final ok = await ref.read(notificationServiceProvider).requestPermission();
          if (context.mounted) _snack(context, ok ? 'On. You will hear when to lift.' : 'Notifications are off. Turn them on in the phone\'s Settings, under Spotter.');
        },
      ),
      SwitchListTile(
        key: const ValueKey('streak-reminder'),
        title: const Text('Streak about to end'),
        subtitle: const Text('At 18:00, on a day you must train to keep it'),
        value: s.streakReminder,
        onChanged: ref.read(settingsControllerProvider).setStreakReminder,
      ),
    ]);
  }
}

class _DataRows extends ConsumerWidget {
  const _DataRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Note('Your training is yours. Save a copy now and then: deleting the app deletes what is in it.'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(child: _ExportButton(label: 'Save a copy', icon: Icons.ios_share_rounded, csv: false)),
            SizedBox(width: 12),
            Expanded(child: _ExportButton(label: 'As a table', icon: Icons.table_chart_outlined, csv: true)),
          ]),
        ),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionHeader('Bring in')),
        ListTile(
          key: const ValueKey('settings-import'),
          title: const Text('From a Spotter copy'),
          subtitle: const Text('A file saved with "Save a copy"'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(Routes.importSpotter),
        ),
        ListTile(
          key: const ValueKey('settings-liftoff'),
          title: const Text('From Liftoff'),
          subtitle: const Text('Its CSV export'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(Routes.importLiftoff),
        ),
        const _StreakOffsetTile(),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionHeader('Tidy up')),
        ListTile(
          key: const ValueKey('settings-duplicates'),
          title: const Text('Workouts logged twice'),
          subtitle: const Text('Shows them. You decide what goes.'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(Routes.duplicates),
        ),
        // The owner's own programme: nothing of it is in a build that others get.
        if (Content.ownerFile != null) const _ProgramTiles(),
      ]);
}

/// A page of words: a heading and a paragraph, again and again.
class _Words extends StatelessWidget {
  const _Words(this.parts);
  final List<(String, String)> parts;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (title, text) in parts) ...[
          const SizedBox(height: 16),
          Text(title, style: AppType.titleL.copyWith(fontSize: 24, color: t.text)),
          const SizedBox(height: 6),
          Text(text, style: AppType.body.copyWith(color: t.textSecondary, height: 1.45)),
        ],
      ]),
    );
  }
}

class _Privacy extends StatelessWidget {
  const _Privacy();

  @override
  Widget build(BuildContext context) => _Words([
        ('Everything stays here', 'Your workouts, your weight and your health data live on this ${PlatformWords.device} only. There is no account and no server, so nobody else can see them, us included.'),
        ('Health data', 'Spotter reads sleep, heart rate and bodyweight from ${PlatformWords.health} if you let it, to work out how rested you are. It is never sent anywhere, never sold and never used for ads.'),
        ('No tracking', 'Spotter does not count what you tap, does not show ads and has no trackers inside.'),
        ('What can leave, and only by your hand', 'A copy you save, a card you share, and feedback you send. You see each of them before it goes, and you pick where it goes.'),
        ('Deleting it', 'Delete the app and everything in it is gone. Workouts saved to ${PlatformWords.health} stay there until you remove them.'),
      ]);
}

class _About extends StatelessWidget {
  const _About();

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Words([
          ('Not medical advice', 'Spotter suggests weights from what you logged. It does not know about injuries or illness. If something hurts, stop. If you are unsure whether to train, ask a doctor.'),
        ]),
        const SizedBox(height: 16),
        ListTile(
          key: const ValueKey('about-version'),
          title: const Text('Spotter Beta'),
          subtitle: const Text('Version $appVersion'),
          // Testers are asked for it now and then.
          onLongPress: () => context.push(Routes.errorLog),
        ),
        ListTile(
          key: const ValueKey('about-errors'),
          title: const Text('Error log'),
          subtitle: const Text('What went wrong, kept on this phone'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(Routes.errorLog),
        ),
        ListTile(
          key: const ValueKey('about-licences'),
          title: const Text('Licences'),
          subtitle: const Text('The open work Spotter is built on'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => showLicensePage(context: context, applicationName: 'Spotter Beta', applicationVersion: appVersion),
        ),
        ListTile(
          key: const ValueKey('credits'),
          title: const Text('Credits'),
          subtitle: Text(
            'Exercise names and steps: exercises-dataset by Hasan Emir Yıldırım (MIT).${Content.gymVisualLicensed ? ' Exercise animations © Gym visual, gymvisual.com.' : ''} '
            'Type: Barlow by Jeremy Tribby (OFL).',
          ),
        ),
      ]);
}

/// Debug and profile builds only: never compiled into a release.
class _BuilderTools extends ConsumerWidget {
  const _BuilderTools();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SectionHeader('Not in the app people get'),
        Rows(children: [
          PlainRow(key: const ValueKey('animation-lab-tile'), title: 'Animation lab', onTap: () => context.push(Routes.animationLab)),
          if (kDebugMode) PlainRow(title: 'Debug menu', onTap: () => context.push(Routes.debug)),
          if (kDebugMode) PlainRow(key: const ValueKey('debug-balance'), title: 'Credits balance', onTap: () => editBalanceDebug(context, ref)),
        ]),
      ]);
}

Future<RepRange?> _editRange(BuildContext context, String title, RepRange current) {
    var min = current.min, max = current.max;
    return showAppDialog<RepRange>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(title),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            _CounterTile(
              title: 'Minimum',
              value: '$min',
              onMinus: min > 1 ? () => setState(() => min--) : null,
              onPlus: min < max ? () => setState(() => min++) : null,
            ),
            _CounterTile(
              title: 'Maximum',
              value: '$max',
              onMinus: max > min ? () => setState(() => max--) : null,
              onPlus: max < 30 ? () => setState(() => max++) : null,
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(RepRange(min, max)), child: const Text('Save')),
          ],
        ),
      ),
    );
  }

class _CounterTile extends StatelessWidget {
  const _CounterTile({required this.title, this.subtitle, required this.value, required this.onMinus, required this.onPlus});
  final String title;
  final String? subtitle;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(iconSize: 28, onPressed: onMinus, icon: const Icon(Icons.remove_circle_outline_rounded)),
        SizedBox(width: 28, child: RollingText(value, align: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18))),
        IconButton(iconSize: 28, onPressed: onPlus, icon: const Icon(Icons.add_circle_outline_rounded)),
      ]),
    );
  }
}

class _ExportButton extends ConsumerStatefulWidget {
  const _ExportButton({required this.label, required this.icon, required this.csv});
  final String label;
  final IconData icon;
  final bool csv;

  @override
  ConsumerState<_ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends ConsumerState<_ExportButton> {
  bool _busy = false;

  Future<void> _export() async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _busy = true);
    try {
      await ref.read(exportServiceProvider).share(csv: widget.csv, origin: origin);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('The copy could not be saved. Try again.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _busy ? null : _export,
      icon: SizedBox.square(dimension: 20, child: Swap(id: _busy, sized: false, alignment: Alignment.center, child: _busy ? const Padding(padding: EdgeInsets.all(1), child: CircularProgressIndicator(strokeWidth: 2)) : Icon(widget.icon, size: 20))),
      label: Text(widget.label),
    );
  }
}

class _ProgramTiles extends ConsumerWidget {
  const _ProgramTiles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final program = ref.watch(programProvider).value;
    return Column(children: [
      ListTile(
        leading: const Icon(Icons.calendar_view_week_rounded),
        title: Text(program?.name ?? 'Program'),
        subtitle: const Text('One fixed weekly template: the same sets, reps and effort every session. Train on any days you like.'),
      ),
      FutureBuilder<List<String>>(
        future: ProgramRepository.restoredSetCounts(ref.read(databaseProvider)),
        builder: (context, snap) {
          final fixed = snap.data ?? const [];
          if (fixed.isEmpty) return const SizedBox.shrink();
          return ListTile(
            key: const ValueKey('restored-set-counts'),
            leading: const Icon(Icons.playlist_add_check_rounded),
            title: const Text('Set counts restored'),
            subtitle: Text('A Red day had saved fewer sets into these routines:\n${fixed.join('\n')}'),
          );
        },
      ),
      ListTile(
        leading: const Icon(Icons.restart_alt_rounded),
        title: const Text('Reinstall my Min-Max routines'),
        subtitle: const Text('Replaces all routines with the five program routines (history is kept)'),
        onTap: () async {
          final ok = await confirm(context,
              title: 'Replace routines?', message: 'All routines will be replaced by your five Min-Max Phase 2 routines.', action: 'Replace');
          if (!ok || program == null) return;
          final skipped = await ref.read(programRepositoryProvider).installMyRoutines(
                program: program,
                definition: await ProgramRepository.loadMyRoutines(),
                catalog: await ref.read(catalogProvider.future),
                settings: ref.read(currentSettingsProvider),
                now: ref.read(clockProvider)(),
              );
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(skipped.isEmpty ? 'Routines installed' : 'Installed; skipped: ${skipped.join(', ')}'),
            ));
          }
        },
      ),
    ]);
  }

}


/// The streak carried over from Liftoff: shown and editable, never turned into sessions.
class _StreakOffsetTile extends ConsumerWidget {
  const _StreakOffsetTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offset = ref.watch(streakOffsetProvider).value;
    return ListTile(
      key: const ValueKey('streak-offset'),
      title: const Text('Streak from another app'),
      subtitle: Text(offset == null
          ? 'Keeps counting from where you were'
          : '${offset.days} days on ${DateFormat.yMMMd().format(offset.date)}, counted on from there'),
      trailing: Text(offset == null ? 'Set' : '${offset.days} d', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      onTap: () async {
        final v = await promptNumber(
          context,
          title: 'Streak from another app',
          suffix: 'days',
          decimal: false,
          initial: offset?.days.toDouble(),
          message: 'How many days it was on ${DateFormat.yMMMd().format(offset?.date ?? DateTime.now())}.',
        );
        if (v == null || v < 0 || v > 5000) return;
        final db = ref.read(databaseProvider);
        if (v == 0) {
          await db.deleteSetting(StreakOffset.settingKey);
        } else {
          await db.putSetting(StreakOffset.settingKey, StreakOffset(date: offset?.date ?? ref.read(clockProvider)(), days: v.round()).encode());
        }
      },
    );
  }
}
