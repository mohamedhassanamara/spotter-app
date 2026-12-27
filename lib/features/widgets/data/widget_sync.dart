import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/dates.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart' show bandColor;
import '../../companion/rig/mascot_painter.dart';
import '../../companion/rig/mascot_pose.dart';
import '../../gamification/domain/streaks.dart';
import '../../ranks/domain/ranks.dart' show Tier;
import '../../ranks/presentation/rank_badge.dart';
import '../../workout/data/session_repository.dart';
import '../../workout/domain/workout_activity.dart';
import '../../workout/presentation/workout_actions.dart' show nextRoutine;

/// The colors the native surfaces (widgets, Watch) draw in: the theme in use. ARGB numbers.
Map<String, Object> nativePalette(ThemePack pack) {
  final c = pack.colors;
  int on(Color color, Color back) => readableOn(color, back, min: 3).toARGB32();
  return {
    'accent': on(c.primary, c.surface),
    'onAccent': c.onPrimary.toARGB32(),
    'warm': on(c.warning, c.surface),
    'streak': on(c.streak, c.surface),
    'background': c.background.withValues(alpha: 1).toARGB32(),
    'panel': c.surface.withValues(alpha: 1).toARGB32(),
    'track': c.surfaceTop.withValues(alpha: 1).toARGB32(),
    'text': c.textPrimary.toARGB32(),
    'secondary': readableOn(c.textSecondary, c.surface).toARGB32(),
    'dark': !pack.isLight,
  };
}

/// About how long a routine takes: its working sets at 45 s each plus the rest after them, to the nearest 5 minutes.
int routineMinutes(Iterable<RoutineExercise> exercises) {
  final seconds = exercises.fold<int>(0, (a, e) => a + e.targetSets * (45 + e.restSeconds));
  return ((seconds / 300).round() * 5).clamp(5, 240);
}

/// The days trained lately that a widget may need for its week row.
List<String> recentTrainedDays(Map<DateTime, StreakDayMark> marks, DateTime now) => [
      for (final e in marks.entries)
        if (e.value == StreakDayMark.workout && !e.key.isBefore(addDays(dateOnly(now), -14))) dayKey(e.key),
    ]..sort();

/// Everything the widgets show, as the native side reads it (ios/Shared/SpotterWidgetData.swift). Null while the app is still loading, so a
/// half-read database never blanks a widget.
final widgetDataProvider = Provider<Map<String, Object?>?>((ref) {
  ref.watch(dayTickProvider);
  final history = ref.watch(historyProvider).value, routines = ref.watch(routinesProvider).value;
  final catalog = ref.watch(catalogProvider).value, ranks = ref.watch(ranksProvider).value;
  final active = ref.watch(activeSessionProvider);
  if (history == null || routines == null || catalog == null || ranks == null || !active.hasValue) return null;
  final now = ref.watch(clockProvider)();
  final next = nextRoutine(routines, history.sessions.reversed.where((s) => s.routineId != null).firstOrNull?.routineId);
  final streak = ref.watch(dayStreakProvider), level = ref.watch(levelProvider), readiness = ref.watch(todayReadinessProvider);
  final overall = ranks.overall;
  final trained = recentTrainedDays(ref.watch(streakMarksProvider), now);
  final today = dayKey(dateOnly(now));
  return {
    if (next != null && next.exercises.isNotEmpty)
      'next': {
        'name': next.routine.name,
        'exercises': [for (final e in next.exercises) e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId],
        'sets': next.exercises.fold<int>(0, (a, e) => a + e.targetSets),
        'minutes': routineMinutes(next.exercises),
      },
    if (active.value case final session?) 'active': _active(session, (e) => e.row.displayName ?? catalog[e.row.exerciseId]?.name ?? e.row.exerciseId),
    if (streak != null)
      'streak': {
        'days': streak.days,
        'day': today,
        'trained': trained.contains(today),
        if (streak.lastChanceDay case final day?) 'chance': dayKey(day),
        'trainedDays': trained,
      },
    if (overall != null)
      'rank': {
        'label': overall.label,
        'rr': overall.rr,
        'progress': overall.divisionProgress.clamp(0.0, 1.0),
        'color': tierColors[overall.tier.index].toARGB32(),
        // Not read by the widgets: which emblem to draw.
        'tier': overall.tier.index,
        'division': overall.isApex ? 0 : overall.divisionIndex + 1,
      },
    'level': {'level': level.level, 'progress': level.progress.clamp(0.0, 1.0)},
    if (readiness?.score case final score? when !readiness!.calibrating)
      'readiness': {'score': score, 'label': readiness.band.label, 'color': bandColor(readiness.band).toARGB32(), 'day': today},
  };
});

Map<String, Object?> _active(ActiveSession s, String Function(ActiveExercise) nameOf) {
  final a = buildWorkoutActivity(s, nameOf: nameOf);
  return {
    'name': s.session.name,
    'startedAt': s.session.startedAt.millisecondsSinceEpoch,
    'done': s.completedWorkingSets,
    'total': s.plannedWorkingSets,
    'exercise': a?.exerciseName ?? s.session.name,
    'target': [if ((a?.setLabel ?? '').isNotEmpty) a!.setLabel, a?.nextTarget ?? ''].join('\n'),
  };
}

/// Hands the widgets their data and pictures. Only iOS has them.
abstract interface class WidgetWriter {
  Future<bool> write(String json, Map<String, Uint8List> images);

  /// Calls [open] with the place a tapped widget asks for, now (the app was opened by it) and later.
  void onLink(void Function(String path) open);
}

class ChannelWidgetWriter implements WidgetWriter {
  const ChannelWidgetWriter();
  static const _channel = MethodChannel('spotter/widgets');

  @override
  Future<bool> write(String json, Map<String, Uint8List> images) async {
    if (kIsWeb || !Platform.isIOS) return false;
    try {
      return await _channel.invokeMethod<bool>('write', {'json': json, 'images': images}) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  void onLink(void Function(String path) open) {
    if (kIsWeb || !Platform.isIOS) return;
    Future<void> take() async {
      try {
        if (await _channel.invokeMethod<String>('link') case final path?) open(path);
      } on MissingPluginException {
        // No widgets here.
      }
    }

    _channel.setMethodCallHandler((c) async {
      if (c.method == 'opened') await take();
    });
    take();
  }
}

final widgetWriterProvider = Provider<WidgetWriter>((ref) => const ChannelWidgetWriter());

final widgetSyncProvider = Provider<WidgetSync>((ref) {
  final sync = WidgetSync(ref);
  ref.onDispose(sync.dispose);
  return sync;
});

/// Keeps the widgets current: a short moment after anything on them changes, the data is written once, with the emblem and Spotter redrawn
/// only when they look different.
class WidgetSync {
  WidgetSync(this._ref);
  final Ref _ref;

  static const delay = Duration(milliseconds: 700);
  Timer? _timer;
  String? _sent;
  String? _emblem;
  String? _mascot;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    _ref.listen(widgetDataProvider, (_, _) => _soon(), fireImmediately: true);
    ActiveTheme.notifier.addListener(_soon);
    spotterWardrobe.addListener(_soon);
  }

  void dispose() {
    _timer?.cancel();
    if (!_started) return;
    ActiveTheme.notifier.removeListener(_soon);
    spotterWardrobe.removeListener(_soon);
  }

  void _soon() {
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(flush()));
  }

  Future<void> flush() async {
    final data = _ref.read(widgetDataProvider);
    if (data == null) return;
    final json = jsonEncode({...data, 'palette': nativePalette(ActiveTheme.pack)});
    final rank = data['rank'] as Map<String, Object?>?;
    final emblem = '${rank?['tier']}-${rank?['division']}';
    final outfit = spotterWardrobe.value;
    final mascot = '${outfit.skin}|${outfit.top}|${outfit.gear.toList()..sort()}';
    if (json == _sent && emblem == _emblem && mascot == _mascot) return;
    final images = <String, Uint8List>{
      if (emblem != _emblem) 'emblem.png': await emblemPng(rank?['tier'] as int?, rank?['division'] as int? ?? 0),
      if (mascot != _mascot) 'spotter.png': await mascotPng(outfit),
    };
    if (!await _ref.read(widgetWriterProvider).write(json, images)) return;
    _sent = json;
    _emblem = emblem;
    _mascot = mascot;
  }
}

/// The rank emblem as a picture, drawn by the same painter as everywhere in the app.
Future<Uint8List> emblemPng(int? tier, int division, {double width = 330}) =>
    _png(EmblemPainter(tier: tier == null ? null : Tier.values[tier], division: division), Size(width, width * EmblemPainter.boxAspect));

/// Spotter as it is dressed now, waving.
Future<Uint8List> mascotPng(MascotOutfit outfit, {double size = 330}) =>
    _png(MascotPainter(concept: MascotConcept.blob, pose: MascotPose.of(MascotState.waving), outfit: outfit), Size.square(size));

Future<Uint8List> _png(CustomPainter painter, Size size) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.ceil(), size.height.ceil());
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}
