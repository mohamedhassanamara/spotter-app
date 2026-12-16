import 'dart:async';

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/equipment.dart';
import '../../../core/domain/history.dart';
import '../../../core/domain/training.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../../../shell/app_shell.dart';
import '../../coach/data/coach_context.dart';
import '../../home/presentation/home_screen.dart';
import '../../library/data/exercise_repository.dart';
import '../../workout/data/session_repository.dart';
import '../../workout/presentation/active_workout_screen.dart';
import '../data/store_providers.dart';
import '../domain/store_catalog.dart';
import 'purchase_flow.dart';
import 'store_widgets.dart';

enum PreviewTab { home, logger }

/// The live preview of a theme before buying it: the whole app is drawn in the theme while this screen is open (it borrows it, then
/// gives the equipped one back), showing the real Home with the theme's tab bar, and the real logger on a demo workout.
class ThemePreviewScreen extends ConsumerStatefulWidget {
  const ThemePreviewScreen({super.key, required this.themeId, this.initialTab = PreviewTab.home});
  final String themeId;
  final PreviewTab initialTab;

  @override
  ConsumerState<ThemePreviewScreen> createState() => _ThemePreviewScreenState();
}

class _ThemePreviewScreenState extends ConsumerState<ThemePreviewScreen> {
  late PreviewTab _tab = widget.initialTab;
  late final ThemePack _pack = ThemeRegistry.byId(widget.themeId);

  /// A legendary theme: the point of its gradient shown (the slider under the preview).
  double _at = 0;

  @override
  void initState() {
    super.initState();
    // After this frame: borrowing the theme redraws the whole tree, which must not happen in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ActiveTheme.preview(_pack, at: _pack.gradient == null ? null : _at);
    });
  }

  @override
  void dispose() {
    // Give the equipped theme back (after the frame that removes this screen).
    WidgetsBinding.instance.addPostFrameCallback((_) => ActiveTheme.endPreview());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final item = withDeal(ref, StoreCatalog.themeItem(_pack));
    final owned = item.price == 0 || (ref.watch(ownedItemsProvider).value ?? const {}).contains(item.id);
    final equipped = ActiveTheme.equipped.id == _pack.id;
    return Scaffold(
      key: const ValueKey('theme-preview'),
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('PREVIEW', style: AppType.label.copyWith(color: t.textSecondary)),
          Text(_pack.name, style: AppType.titleL.copyWith(fontSize: 22)),
        ]),
        toolbarHeight: 64,
      ),
      body: Column(children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: t.screenMargin),
          child: SSegmented<PreviewTab>(
            segments: const [
              SSegment(PreviewTab.home, 'Home', key: ValueKey('preview-tab-home')),
              SSegment(PreviewTab.logger, 'Logger', key: ValueKey('preview-tab-logger')),
            ],
            selected: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: t.screenMargin),
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), border: Border.all(color: t.hairline, width: 1.5)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(27),
                // A look, not a second app: nothing inside reacts to touches.
                child: IgnorePointer(
                  // A navigator of its own: the screens inside are each the first page, as in the app (no back arrow).
                  child: HeroControllerScope.none(
                    child: Navigator(
                      key: ValueKey(_tab),
                      onGenerateRoute: (_) => PageRouteBuilder<void>(
                        pageBuilder: (_, _, _) => _tab == PreviewTab.home ? const _HomePreview() : const LoggerPreview(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(t.screenMargin, 12, t.screenMargin, 12 + MediaQuery.paddingOf(context).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_pack.tagline.isNotEmpty) Text(_pack.tagline, textAlign: TextAlign.center, style: AppType.caption.copyWith(color: t.textSecondary)),
            if (_pack.gradient != null) ...[
              const SizedBox(height: 6),
              Row(children: [
                Text(_driveStart(_pack.gradient!.drive), style: AppType.caption.copyWith(color: t.textSecondary)),
                Expanded(
                  child: Slider(
                    key: const ValueKey('preview-gradient'),
                    value: _at,
                    onChanged: (v) {
                      setState(() => _at = v);
                      ActiveTheme.preview(_pack, at: v);
                    },
                  ),
                ),
                Text(_driveEnd(_pack.gradient!.drive), style: AppType.caption.copyWith(color: t.textSecondary)),
              ]),
            ],
            const SizedBox(height: 10),
            if (equipped)
              const SButton(label: 'Equipped', icon: Icons.check_rounded, variant: SButtonVariant.secondary, onPressed: null)
            else if (owned)
              SButton(
                key: const ValueKey('preview-equip'),
                label: 'Equip',
                onPressed: () async {
                  await ref.read(storeActionsProvider).equipTheme(_pack.id);
                  if (context.mounted) context.pop();
                },
              )
            else
              SButton(
                key: const ValueKey('preview-buy'),
                label: item.listPrice == null ? 'Buy for ${formatCredits(item.price)}' : 'Buy for ${formatCredits(item.price)} (${item.percentOff}% off)',
                icon: Icons.lock_open_rounded,
                onPressed: () async {
                  final bought = await runPurchase(context, ref, PurchaseSubject.item(item));
                  if (bought && context.mounted && ActiveTheme.equipped.id == _pack.id) context.pop();
                },
              ),
          ]),
        ),
      ]),
    );
  }
}

String _driveStart(DynamicDrive d) => switch (d) { DynamicDrive.workout => 'First set', DynamicDrive.timeOfDay => '0:00', DynamicDrive.streak => 'Day 1' };
String _driveEnd(DynamicDrive d) => switch (d) { DynamicDrive.workout => 'Last set', DynamicDrive.timeOfDay => '24:00', DynamicDrive.streak => '60 days' };

/// The real Home in the theme, with the theme's tab bar floating over it.
class _HomePreview extends StatelessWidget {
  const _HomePreview();

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      const Positioned.fill(child: HomeScreen()),
      Positioned(
        left: 12,
        right: 12,
        bottom: 12,
        child: FloatingTabBar(tabs: AppShell.tabs, currentIndex: 0, onSelect: (_) {}),
      ),
    ]);
  }
}

class _SilentNotifications extends NotificationService {
  @override
  Future<void> init() async {}
  @override
  Future<void> scheduleRestDone(DateTime at, {String body = ''}) async {}
  @override
  Future<void> cancelRest() async {}
}

/// The real logger on a demo workout, in a database of its own (in memory): nothing touches the lifter's data, nothing speaks.
class LoggerPreview extends ConsumerStatefulWidget {
  const LoggerPreview({super.key});

  @override
  ConsumerState<LoggerPreview> createState() => _LoggerPreviewState();
}

class _LoggerPreviewState extends ConsumerState<LoggerPreview> {
  ProviderContainer? _container;
  AppDatabase? _db;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    final real = ref.read(databaseProvider);
    final db = AppDatabase(NativeDatabase.memory());
    // The lifter's own exercises (their first routine's), so the preview looks like their workout; a few library lifts otherwise.
    final catalog = await ref.read(catalogProvider.future);
    final routines = await ref.read(routinesProvider.future);
    final ids = <String>[
      ...?routines.firstOrNull?.exercises.map((e) => e.exerciseId),
      ...catalog.keys,
    ].where(catalog.containsKey).toSet().take(3).toList();
    for (final row in await (real.select(real.exercises)..where((t) => t.id.isIn(ids))).get()) {
      await db.into(db.exercises).insert(row);
    }
    // Spotter as the lifter has it, but silent.
    for (final s in await real.select(real.appSettings).get()) {
      await db.putSetting(s.key, s.value);
    }
    final now = ref.read(clockProvider)();
    final previewCatalog = await ExerciseRepository(db).watchCatalog().first;
    final coach = CoachContext(history: TrainingHistory.empty, readiness: null, overloaded: const {}, freezes: const {}, increments: Increments.defaults, now: now);
    final sessions = SessionRepository(db);
    final id = await sessions.start(name: 'Preview workout', coach: coach, catalog: previewCatalog);
    for (final (i, exId) in ids.indexed) {
      final info = previewCatalog[exId];
      if (info == null) continue;
      await sessions.addExercise(sessionId: id, info: info, range: const RepRange(8, 12), targetSets: i == 0 ? 3 : 2, restSeconds: 90, targetRir: 2, coach: coach);
    }
    // The first set done, so a ticked row and the rest of the logger's states show.
    final first = await (db.select(db.workoutSets)..orderBy([(t) => OrderingTerm.asc(t.id)])..limit(1)).getSingleOrNull();
    if (first != null) {
      await (db.update(db.workoutSets)..where((t) => t.id.equals(first.id)))
          .write(WorkoutSetsCompanion(completed: const Value(true), completedAt: Value(now), weight: Value(first.weight == 0 ? 40 : first.weight), reps: const Value(10)));
    }
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      notificationServiceProvider.overrideWithValue(_SilentNotifications()),
      clockProvider.overrideWithValue(() => now),
    ]);
    if (!mounted) {
      container.dispose();
      await db.close();
      return;
    }
    setState(() {
      _db = db;
      _container = container;
    });
  }

  @override
  void dispose() {
    _container?.dispose();
    _db?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _container;
    if (c == null) return const Center(child: CircularProgressIndicator());
    return UncontrolledProviderScope(container: c, child: const ActiveWorkoutScreen());
  }
}
