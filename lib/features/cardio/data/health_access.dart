import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/platform/platform_words.dart';
import '../../../core/providers.dart';
import '../../../core/ui/ui.dart';
import '../../readiness/domain/metrics_aggregator.dart' show TimedValue;
import 'cardio_health_source.dart';
import 'cardio_providers.dart';

const _kAskResult = 'cardio_health_ask_result';
const _kAskAt = 'cardio_health_ask_at';

/// The cardio Health types (VO2 max, heart rate, walking heart rate, heart-rate recovery, date of birth, sex, workouts) were added after the
/// first permission prompt, and the first prompt (the `health` plugin's) never listed them: nothing ever asked for them. This asks whenever
/// Health says it would still show the sheet, and remembers what came back. Returns true when it asked.
class CardioHealthAccess {
  CardioHealthAccess(this._ref);
  final Ref _ref;

  Future<bool> ensure() async {
    final source = _ref.read(cardioHealthSourceProvider);
    if (await source.askState() != HealthAskState.shouldAsk) return false;
    final ok = await source.requestPermissions();
    final db = _ref.read(databaseProvider);
    await db.putSetting(_kAskResult, ok ? 'sheet shown' : 'request failed');
    await db.putSetting(_kAskAt, _ref.read(clockProvider)().toIso8601String());
    _ref.invalidate(cardioSnapshotProvider);
    return true;
  }
}

final cardioHealthAccessProvider = Provider((ref) => CardioHealthAccess(ref));

/// What the VO2 max read amounts to, for the diagnostics.
class Vo2Diagnostics {
  const Vo2Diagnostics({required this.askState, this.requestResult, this.requestedAt, required this.sampleCount, this.latest});
  final HealthAskState askState;
  final String? requestResult;
  final DateTime? requestedAt;
  final int sampleCount;
  final TimedValue? latest;

  bool get found => latest != null;

  String get summary {
    final ask = switch (askState) {
      HealthAskState.shouldAsk => 'Health has not been asked for VO2 max yet',
      HealthAskState.asked => 'Health was asked (granted or not: Health does not say)',
      HealthAskState.unknown => 'Permission state unknown',
    };
    return [
      'Permission: $ask',
      'Last request: ${requestResult ?? 'none from this version'}${requestedAt == null ? '' : ' at ${requestedAt!.toIso8601String().substring(0, 16).replaceFirst('T', ' ')}'}',
      'VO2 max samples found: $sampleCount',
      'Latest sample: ${latest == null ? 'none' : '${latest!.value.toStringAsFixed(1)} mL/(kg·min) on ${latest!.from.toIso8601String().substring(0, 10)}'}',
    ].join('\n');
  }
}

final vo2DiagnosticsProvider = FutureProvider.autoDispose<Vo2Diagnostics>((ref) async {
  final source = ref.watch(cardioHealthSourceProvider);
  final db = ref.watch(databaseProvider);
  final now = ref.watch(clockProvider)();
  final all = await source.vo2Max(DateTime(2000), now);
  final latest = await source.latestVo2Max();
  final at = await db.getSetting(_kAskAt);
  return Vo2Diagnostics(
    askState: await source.askState(),
    requestResult: await db.getSetting(_kAskResult),
    requestedAt: at == null ? null : DateTime.tryParse(at),
    sampleCount: all.length,
    latest: latest,
  );
});

/// How to give Spotter access to Cardio Fitness in Health. The wording is what the system shows. On iOS there is no URL that opens that
/// page, so the button opens the Health app itself (where the path starts) and the steps are written out; on Android the button opens
/// Health Connect's own settings.
String get vo2HowToEnable => PlatformWords.isAndroid
    ? 'Open Health Connect → App permissions → Spotter → allow VO2 max (and Heart rate, Resting heart rate, Exercise). Your watch\'s app '
        '(Fitbit, Samsung Health, Garmin…) also has to share its data with Health Connect. Then come back and pull to refresh.'
    : 'Open the Health app → tap your profile picture (top right) → Privacy → Apps → Spotter → turn on Cardio Fitness (and Heart Rate, '
        'Resting Heart Rate, Workouts). Then come back and pull to refresh.';

const _settingsChannel = MethodChannel('spotter/cardio_health');

/// Opens where Health access is managed: the Health app on iOS, Health Connect on Android.
Future<bool> openHealthApp() async {
  try {
    if (!kIsWeb && Platform.isAndroid) return await _settingsChannel.invokeMethod<bool>('openHealthSettings') ?? false;
    return await launchUrl(Uri.parse('x-apple-health://'));
  } catch (_) {
    return false;
  }
}

/// This app's page in the system Settings (exists for every app). Health permissions are not on it on iOS; for those use
/// [openHealthApp] and the steps above.
Future<bool> openAppSettings() async {
  try {
    if (!kIsWeb && Platform.isAndroid) return await _settingsChannel.invokeMethod<bool>('openAppSettings') ?? false;
    return await launchUrl(Uri.parse('app-settings:'));
  } catch (_) {
    return false;
  }
}

/// The dialog every "no VO2 max / no Health access" message offers: the steps, a button that asks again, and one that opens Health.
Future<void> showHealthHelp(BuildContext context, WidgetRef ref, {String title = 'How to enable', String? message}) => showAppDialog<void>(
      context: context,
      builder: (ctx) => AppDialog(
        stacked: true,
        title: title,
        message: message ?? vo2HowToEnable,
        actions: [
          SButton(
            key: const ValueKey('health-help-ask'),
            label: 'Ask Health again',
            onPressed: () async {
              Navigator.pop(ctx);
              final asked = await ref.read(cardioHealthAccessProvider).ensure();
              if (!asked) await ref.read(cardioHealthSourceProvider).requestPermissions();
              ref.invalidate(cardioSnapshotProvider);
            },
          ),
          SButton(key: const ValueKey('health-help-open'), label: PlatformWords.isAndroid ? 'Open Health Connect' : 'Open Health', variant: SButtonVariant.secondary, background: ctx.tokens.track, onPressed: () async {
            Navigator.pop(ctx);
            await openHealthApp();
          }),
          SButton(key: const ValueKey('health-help-close'), label: 'Close', variant: SButtonVariant.text, onPressed: () => Navigator.pop(ctx)),
        ],
      ),
    );

/// Diagnostics dialog: permission request result, number of samples, latest sample.
Future<void> showVo2Diagnostics(BuildContext context, WidgetRef ref) async {
  ref.invalidate(vo2DiagnosticsProvider);
  final d = await ref.read(vo2DiagnosticsProvider.future);
  if (!context.mounted) return;
  await showAppDialog<void>(
    context: context,
    builder: (ctx) => AppDialog(
      stacked: true,
      title: 'VO2 max diagnostics',
      message: d.summary,
      actions: [
        SButton(key: const ValueKey('vo2-diag-help'), label: 'How to enable', onPressed: () {
          Navigator.pop(ctx);
          showHealthHelp(context, ref);
        }),
        SButton(key: const ValueKey('vo2-diag-close'), label: 'Close', variant: SButtonVariant.text, onPressed: () => Navigator.pop(ctx)),
      ],
    ),
  );
}
