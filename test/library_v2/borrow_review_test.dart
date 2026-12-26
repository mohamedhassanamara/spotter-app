// Library review → Fallbacks: a custom exercise's borrowed demo is applied only on approval, saved in the fixes export
// (overrides.json → borrowed_demos), and never changes the exercise itself.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/debug/presentation/library_review_screen.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';

import '../owner_assets.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final libraryJson = File(LibraryMeta.assetPath).readAsStringSync();
  const customId = 'Pallof_Press';

  ExerciseInfo custom() => ExerciseInfo(
        id: customId,
        name: 'Pallof Press',
        primaryMuscles: const ['abdominals'],
        secondaryMuscles: const [],
        equipment: 'cable',
        level: null,
        mechanic: null,
        category: null,
        instructions: const [],
        images: const [],
        isCustom: true,
        isFavorite: false,
        notes: null,
      );

  testWidgets('approve a candidate, export it, then go back to the silhouette', (tester) async {
    serveOwnerAssets();
    LibraryMeta.load(libraryJson);
    final candidates = LibraryMeta.candidatesFor(customId);
    expect(candidates, isNotEmpty);
    expect(LibraryMeta.borrowedFor(customId), isNull, reason: 'nothing is pre-approved');

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    tester.view.physicalSize = const Size(430, 1000) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final info = custom();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        catalogProvider.overrideWith((ref) => Stream.value({customId: info})),
        routinesProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp(theme: buildAppTheme(), home: const LibraryReviewScreen()),
    ));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('library-review-fallbacks')));
    await tester.pump();
    expect(find.byKey(const ValueKey('review-$customId')), findsOneWidget);
    expect(find.textContaining('demo candidates'), findsOneWidget);

    // Approve the first candidate.
    await tester.tap(find.byKey(const ValueKey('review-$customId')));
    await tester.pumpAndSettle();
    for (final c in candidates) {
      expect(find.byKey(ValueKey('borrow-${c.media}')), findsOneWidget);
    }
    await tester.runAsync(() async {
      await tester.tap(find.byKey(ValueKey('borrow-${candidates.first.media}')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(LibraryMeta.borrowedFor(customId)?.media, candidates.first.media);
    expect(find.textContaining('Similar movement: ${candidates.first.name}'), findsOneWidget);
    final saved = (await tester.runAsync(() => LibraryFixes(db).export()))!;
    expect((jsonDecode(saved) as Map)['borrowed_demos'], {customId: candidates.first.media});
    // The custom itself is untouched: still custom, same id, same muscles.
    expect(LibraryMeta.of(customId), isNull);
    expect(info.isCustom, isTrue);

    // Keep the silhouette.
    await tester.tap(find.byKey(const ValueKey('review-$customId')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('borrow-none')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(LibraryMeta.borrowedFor(customId), isNull);
    final cleared = (await tester.runAsync(() => LibraryFixes(db).export()))!;
    expect((jsonDecode(cleared) as Map)['borrowed_demos'], {customId: null});

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 5));
  });
}
