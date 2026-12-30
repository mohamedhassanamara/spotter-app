import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';
import 'package:spotter/features/tutorials/presentation/exercise_demo.dart';

import '../support/v2_catalog.dart';

void main() {
  setUp(loadLibraryMeta);
  Widget host(Widget w) => ProviderScope(child: MaterialApp(home: Center(child: SizedBox(width: 300, child: w))));
  const id = 'Barbell_Bench_Press_-_Medium_Grip';

  testWidgets('the movement goes through its positions, pauses on a tap and runs at half speed', (tester) async {
    final frames = (await tester.runAsync(() => MovementFrames.load(LibraryMeta.stepsAsset(id))))!;
    expect(frames.frames.length, greaterThanOrEqualTo(3), reason: 'three steps');
    await tester.pumpWidget(host(MovementPicture(exerciseId: id, load: (_) async => frames)));
    await tester.pump();
    final state = tester.state<MovementPictureState>(find.byType(MovementPicture));
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.frame, 0);
    await tester.pump(frames.durations.first);
    expect(state.frame, 1);
    await tester.tap(find.byKey(const ValueKey('demo-picture')));
    await tester.pump();
    expect(state.playing, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(state.frame, 1);
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.tap(find.text('1×'));
    await tester.pump();
    expect(find.text('0.5×'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an exercise someone added, or a picture that does not open: the body with its muscles', (tester) async {
    await tester.pumpWidget(host(const ExerciseDemo(exerciseId: 'custom_1')));
    expect(find.byKey(const ValueKey('demo-generated')), findsOneWidget);
    await tester.pumpWidget(host(MovementPicture(exerciseId: id, load: (_) async => throw StateError('broken'))));
    await tester.pump();
    expect(find.byKey(const ValueKey('demo-generated')), findsOneWidget);
  });
}
