import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../watch/presentation/watch_settings_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../app_providers.dart';
import '../../gamification/domain/streaks.dart';
import '../../../core/domain/training.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../coach/domain/suggestion_engine.dart' show formatKg;
import '../../export/data/export_service.dart';
import '../../cardio/data/health_access.dart';
import '../../companion/presentation/spotter_settings_card.dart';
import '../../store/presentation/appearance_card.dart';
import 'cardio_settings_card.dart';
import 'gym_equipment_card.dart';
import '../../../core/platform/platform_words.dart';

/// The version in pubspec.yaml (test/widget/app_version_test.dart keeps the two the same).
const appVersion = '1.1.0';

/// A short menu: what you change often is right here, the rest is one page per topic.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentSettingsProvider);
    final bw = ref.watch(latestBodyWeightProvider).value;
    Widget row(String id, IconData icon, String title, String subtitle, List<Widget> Function(BuildContext, WidgetRef) children) => ListRow(
          key: ValueKey('settings-$id'),
          icon: icon,
          title: Text(title),
          subtitle: Text(subtitle),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _SettingsPage(title: title, children: children))),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          const SectionHeader('You'),
          ListCard(children: [
            ListRow(
              key: const ValueKey('settings-bodyweight'),
              icon: Icons.monitor_weight_outlined,
              chevron: false,
              title: const Text('Bodyweight'),
              subtitle: Text(bw == null
                  ? 'Not set: needed for ranks'
                  : '${bw.source == 'health' ? 'From ${PlatformWords.health}' : 'Entered manually'} · ${DateFormat.yMMMd().format(bw.measuredAt)}'),
              trailing: RollingText(bw == null ? 'Set' : '${formatKg(bw.kg)} kg', align: TextAlign.end, style: _valueStyle),
              onTap: () async {
                final v = await promptNumber(context, title: 'Bodyweight', initial: bw?.kg, suffix: 'kg');
                if (v == null) return;
                if (v < 30 || v > 300) {
                  if (context.mounted) _snack(context, 'Enter a bodyweight between 30 and 300 kg');
                  return;
                }
                await ref.read(bodyWeightRepositoryProvider).addManual(v);
              },
            ),
            row('appearance', Icons.palette_outlined, 'Appearance', 'Theme and app icon', (_, _) => const [AppearanceCard()]),
            row('spotter', Icons.sentiment_satisfied_rounded, 'Spotter', 'When and how it talks', (_, _) => const [SpotterSettingsCard()]),
          ]),
          const SectionHeader('Training'),
          ListCard(children: [
            row('defaults', Icons.tune_rounded, 'Workout defaults', 'Reps ${s.compoundRange} and ${s.isolationRange} · rest ${formatClock(Duration(seconds: s.defaultRestCompound))}', _training),
            row('gym', Icons.fitness_center_rounded, 'My gym equipment', 'Bars, plates, stacks and weight steps', (_, _) => const [GymEquipmentCard()]),
            row('cardio', Icons.directions_run_rounded, 'Cardio', 'Heart rate, zones and VO2 max', (_, _) => const [CardioSettingsCard()]),
            row('reminders', Icons.notifications_none_rounded, 'Streak and alerts', 'Rest timer, last-chance reminder', _reminders),
          ]),
          const SectionHeader('Your data'),
          ListCard(children: [
            row('watch', Icons.watch_rounded, PlatformWords.isAndroid ? 'Watch' : 'Apple Watch', 'Train from your wrist', (_, _) => const [WatchSettingsCard()]),
            row('health', Icons.favorite_border_rounded, PlatformWords.health, 'Sync and permissions', _health),
            row('data', Icons.folder_open_rounded, 'Export and import', 'Keep a copy, or bring your history', _data),
          ]),
          const SectionHeader('About'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('Spotter $appVersion'),
                subtitle: Text('All data stays on this ${PlatformWords.device}. Long-press for the error log.'),
                // Release builds too: the error log is how bugs get reported from the phone.
                onLongPress: () => context.push(Routes.errorLog),
              ),
              const ListTile(
                key: ValueKey('credits'),
                leading: Icon(Icons.copyright_rounded),
                title: Text('Credits'),
                subtitle: Text(
                  'Exercise animations © Gym visual — https://gymvisual.com/ (redistributed in exercises-dataset with the rights '
                  'holder\'s permission; not covered by its MIT license). Exercise data: exercises-dataset by Hasan Emir Yıldırım '
                  '(github.com/hasaneyldrm/exercises-dataset, MIT).',
                ),
              ),
              // Profile builds have no debug menu (it can wipe data), only the lab.
              if (kProfileMode)
                ListTile(
                  key: const ValueKey('animation-lab-tile'),
                  leading: Icon(Icons.whatshot_rounded, color: AppColors.warning),
                  title: const Text('Animation lab'),
                  subtitle: const Text('The streak flames and the particles'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(Routes.animationLab),
                ),
              if (kDebugMode)
                ListTile(
                  leading: Icon(Icons.bug_report_outlined, color: AppColors.warning),
                  title: const Text('Debug menu'),
                  subtitle: const Text('Galleries and checks (debug builds only)'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(Routes.debug),
                ),
              if (kDebugMode)
                ListTile(
                  key: const ValueKey('debug-balance'),
                  leading: Icon(Icons.toll_rounded, color: AppColors.warning),
                  title: const Text('Credits balance'),
                  subtitle: const Text('Set the balance (debug builds only, recorded in the wallet)'),
                  onTap: () => editBalanceDebug(context, ref),
                ),
            ]),
          ),
        ],
      ),
    );
  }

  static List<Widget> _training(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentSettingsProvider);
    final ctrl = ref.read(settingsControllerProvider);
    return [
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                title: const Text('Compound rep range'),
                subtitle: const Text('Default for new routine exercises'),
                trailing: RollingText('${s.compoundRange}', align: TextAlign.end, style: _valueStyle),
                onTap: () async {
                  final r = await _editRange(context, 'Compound rep range', s.compoundRange);
                  if (r != null) await ctrl.setCompoundRange(r);
                },
              ),
              ListTile(
                title: const Text('Isolation rep range'),
                subtitle: const Text('Default for new routine exercises'),
                trailing: RollingText('${s.isolationRange}', align: TextAlign.end, style: _valueStyle),
                onTap: () async {
                  final r = await _editRange(context, 'Isolation rep range', s.isolationRange);
                  if (r != null) await ctrl.setIsolationRange(r);
                },
              ),
              _CounterTile(
                title: 'Target reps in reserve',
                subtitle: 'Default RIR for new routine exercises',
                value: '${s.defaultRir}',
                onMinus: s.defaultRir > 0 ? () => ctrl.setDefaultRir(s.defaultRir - 1) : null,
                onPlus: s.defaultRir < 5 ? () => ctrl.setDefaultRir(s.defaultRir + 1) : null,
              ),
              ListTile(
                title: const Text('Rest after compounds'),
                trailing: RollingText(formatClock(Duration(seconds: s.defaultRestCompound)), align: TextAlign.end, style: _valueStyle),
                onTap: () async {
                  final v = await promptNumber(context, title: 'Rest after compounds', initial: s.defaultRestCompound.toDouble(), suffix: 's', decimal: false);
                  if (v != null && v >= 15 && v <= 900) await ctrl.setRestCompound(v.round());
                },
              ),
              ListTile(
                title: const Text('Rest after isolations'),
                trailing: RollingText(formatClock(Duration(seconds: s.defaultRestIsolation)), align: TextAlign.end, style: _valueStyle),
                onTap: () async {
                  final v = await promptNumber(context, title: 'Rest after isolations', initial: s.defaultRestIsolation.toDouble(), suffix: 's', decimal: false);
                  if (v != null && v >= 15 && v <= 900) await ctrl.setRestIsolation(v.round());
                },
              ),
            ]),
          ),
    ];
  }

  static List<Widget> _reminders(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentSettingsProvider);
    final ctrl = ref.read(settingsControllerProvider);
    return [
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('Enable rest-timer alerts'),
              subtitle: const Text('An alert when rest is over, even with the phone locked'),
              onTap: () async {
                final ok = await ref.read(notificationServiceProvider).requestPermission();
                if (context.mounted) {
                  _snack(context, ok ? 'Rest-timer alerts enabled' : 'Notifications are off. Enable them in iOS Settings → Spotter.');
                }
              },
            ),
          ),
          const SectionHeader('Streak'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              const _StreakOffsetTile(),
              SwitchListTile(
                key: const ValueKey('streak-reminder'),
                title: const Text('Last-chance reminder'),
                subtitle: const Text('18:00 on the day you must train to keep the streak (after two rest days)'),
                value: s.streakReminder,
                onChanged: ctrl.setStreakReminder,
              ),
            ]),
          ),
    ];
  }

  static List<Widget> _health(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(settingsControllerProvider);
    final health = ref.watch(healthSourceProvider);
    final sync = ref.watch(healthSyncProvider);
    return [
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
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
                title: const Text('Request permissions again'),
                subtitle: Text(PlatformWords.isAndroid
                    ? 'If you denied access, change it in ${PlatformWords.reenableAccess}.'
                    : 'If you denied access, change it in the Health app under Sharing → Apps → Spotter.'),
                onTap: () async {
                  await ref.read(cardioHealthAccessProvider).ensure();
                  final ok = await ref.read(healthSourceProvider).requestPermissions();
                  await ctrl.setHealthRequested(true);
                  await ref.read(healthSyncProvider.notifier).sync();
                  if (context.mounted && !ok) {
                    await showHealthHelp(context, ref,
                        title: '${PlatformWords.health} did not answer',
                        message: 'Spotter could not show the ${PlatformWords.health} permission sheet here. If you denied access before, turn it on again: ${PlatformWords.reenableAccess}. Spotter keeps working without it; readiness stays neutral.');
                  }
                },
              ),
            ]),
          ),
    ];
  }

  static List<Widget> _data(BuildContext context, WidgetRef ref) {
    return [
          const SectionHeader('Export'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Everything you logged, in a file you keep. JSON is the full copy another Spotter can read; CSV opens in a spreadsheet.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _ExportButton(label: 'Export JSON', icon: Icons.data_object_rounded, csv: false)),
                  const SizedBox(width: 12),
                  Expanded(child: _ExportButton(label: 'Export CSV', icon: Icons.table_chart_outlined, csv: true)),
                ]),
              ],
            ),
          ),
          const SectionHeader('Import'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                key: const ValueKey('settings-duplicates'),
                leading: const Icon(Icons.content_copy_rounded),
                title: const Text('Possible duplicate workouts'),
                subtitle: const Text('Same day with overlapping times, or created from Health. Nothing is deleted.'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(Routes.duplicates),
              ),
              ListTile(
                key: const ValueKey('settings-import-spotter'),
                leading: const Icon(Icons.move_to_inbox_rounded),
                title: const Text('Import from another Spotter'),
                subtitle: const Text('A file made with Export my data. Nothing you have is replaced.'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(Routes.importSpotter),
              ),
              ListTile(
                leading: const Icon(Icons.download_rounded),
                title: const Text('Import from Liftoff'),
                subtitle: const Text('Workout history from a Liftoff CSV export'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(Routes.importLiftoff),
              ),
            ]),
          ),
    ];
  }

  static const _valueStyle = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);

  static String _syncText(HealthSyncState s) {
    if (s.syncing) return 'Syncing…';
    if (s.error != null) return 'Last sync failed: ${s.error}';
    final r = s.lastResult;
    if (r == null || s.lastSync == null) return 'Not synced yet this session';
    final when = DateFormat.Hm().format(s.lastSync!);
    return 'Synced at $when · ${r.daysWithData}/${r.days} days with data'
        '${r.bodyMass == null ? ' · no body mass' : ' · body mass ${formatKg(r.bodyMass!.kg)} kg'}';
  }

  static void _snack(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  static Future<RepRange?> _editRange(BuildContext context, String title, RepRange current) {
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
}

/// One topic of the settings on a page of its own.
class _SettingsPage extends ConsumerWidget {
  const _SettingsPage({required this.title, required this.children});
  final String title;
  final List<Widget> Function(BuildContext, WidgetRef) children;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: children(context, ref)),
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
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

/// The streak carried over from Liftoff: shown and editable, never turned into sessions.
class _StreakOffsetTile extends ConsumerWidget {
  const _StreakOffsetTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offset = ref.watch(streakOffsetProvider).value;
    return ListTile(
      key: const ValueKey('streak-offset'),
      leading: Icon(Icons.local_fire_department_rounded, color: AppColors.warning),
      title: const Text('Carried-over streak'),
      subtitle: Text(offset == null
          ? 'None. Set the day streak you had in another app; it continues from today.'
          : '${offset.days} days on ${DateFormat.yMMMd().format(offset.date)}, counted on from there'),
      trailing: Text(offset == null ? 'Set' : '${offset.days} d', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      onTap: () async {
        final v = await promptNumber(
          context,
          title: 'Carried-over streak',
          suffix: 'days',
          decimal: false,
          initial: offset?.days.toDouble(),
          message: 'Your streak in days on ${DateFormat.yMMMd().format(offset?.date ?? DateTime.now())}. '
              'Weeks before that date are not checked against your goal.',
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
