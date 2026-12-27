// Library v2 second pass: movement concepts (gym words ↔ dataset words) and the borrowed-demo candidates for fallbacks.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/library/domain/v2/borrow_candidates.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';

void main() {
  final library = jsonDecode(File('assets/library/library.json').readAsStringSync()) as Map<String, dynamic>;
  final targets = [
    for (final e in (library['exercises'] as List).cast<Map<String, dynamic>>())
      if ((e['review'] as List? ?? const []).isEmpty || e['mine'] == true)
        BorrowTarget(
          id: e['id'] as String,
          media: e['media'] as String,
          name: e['name'] as String,
          datasetName: e['source_name'] as String,
          datasetEquipment: e['source_equipment'] as String,
          gear: e['gear'] as String,
        ),
  ];
  List<String> top(List<String> names, String? equipment) =>
      [for (final m in borrowCandidates(names: names, equipment: equipment, library: targets)) m.name];

  group('movement concepts (synonyms)', () {
    test('skullcrusher ↔ lying triceps extension', () {
      expect(conceptsOf('EZ-Bar Skullcrusher'), {'lying-triceps-extension'});
      expect(conceptsOf('barbell lying triceps extension'), {'lying-triceps-extension'});
    });
    test('hip thrust ↔ glute bridge, but a side bridge is not a hip thrust', () {
      expect(conceptsOf('Barbell Hip Thrust'), {'hip-thrust'});
      expect(conceptsOf('barbell glute bridge'), {'hip-thrust'});
      expect(conceptsOf('side bridge hip abduction'), isNot(contains('hip-thrust')));
    });
    test('face pull ↔ cable rear delt row', () {
      expect(conceptsOf('Face Pull'), {'face-pull'});
      expect(conceptsOf('cable rear delt row (with rope)'), contains('face-pull'));
    });
    test('pendulum squat ↔ hack squat / lever squat', () {
      expect(conceptsOf('Pendulum Squat'), {'machine-squat'});
      expect(conceptsOf('sled hack squat'), {'machine-squat'});
      expect(conceptsOf('lever full squat'), {'machine-squat'});
    });
    test('walking lunge ↔ dumbbell lunge', () {
      expect(conceptsOf('Dumbbell Walking Lunge'), {'lunge'});
      expect(conceptsOf('dumbbell lunge'), {'lunge'});
    });
    test('the most specific phrase wins', () {
      expect(conceptsOf('Pallof Press'), {'pallof'});
      expect(conceptsOf('Side Leg Raises'), {'hip-abduction'});
      expect(conceptsOf('Supine Bench Press'), {'bench-press'});
      expect(conceptsOf('Dragon Flag'), {'dragon-flag'});
      expect(conceptsOf('flag'), isEmpty, reason: 'the human flag is not a dragon flag');
    });
    test('plurals and underscores', () {
      expect(conceptsOf('Hand Grippers'), {'grip'});
      expect(conceptsOf('Barbell_Hip_Thrust'), {'hip-thrust'});
    });
  });

  group('candidates', () {
    test('at most 3, best first, every one with a reason', () {
      final c = borrowCandidates(names: const ['Face Pull'], equipment: 'cable', library: targets);
      expect(c.length, lessThanOrEqualTo(3));
      for (var i = 1; i < c.length; i++) {
        expect(c[i - 1].score, greaterThanOrEqualTo(c[i].score));
      }
      expect(c.every((m) => m.why.isNotEmpty && m.sameConcept), isTrue);
    });
    test('the user-given synonyms find their dataset entries', () {
      expect(top(['EZ-Bar Skullcrusher', 'EZ Bar Lying Tricep Extension'], 'e-z curl bar'), contains('Barbell Lying Triceps Extension Skull Crusher'));
      expect(top(['Barbell Hip Thrust'], 'barbell'), contains('Barbell Glute Bridge'));
      expect(top(['Pendulum Squat'], 'machine').first, 'Sled Hack Squat');
      expect(top(['Dumbbell Walking Lunge'], 'dumbbell').first, 'Dumbbell Lunge');
    });
    test('the specific movement beats the generic word', () {
      expect(top(['Pallof Press'], 'cable'), everyElement(contains('Pallof')));
      expect(top(['Dragon Flag'], 'body only'), isNot(contains('Flag')));
    });
    test('all names of an exercise count together', () {
      // "Lying T-Bar Row" alone is ambiguous; the logged name "Chest Supported T-Bar Row" says which movement.
      expect(top(['Lying T-Bar Row', 'Chest Supported T-Bar Row'], 'machine').first, 'Machine T-Bar Row');
    });
    test('nothing unrelated: no candidate without a shared movement unless most words match', () {
      expect(borrowCandidates(names: const ['Zzz Nonsense Movement'], equipment: 'cable', library: targets), isEmpty);
    });
  });

  group('library.json', () {
    test('every listed candidate and borrowed demo is a real library entry', () {
      LibraryMeta.load(File(LibraryMeta.assetPath).readAsStringSync());
      final cands = library['custom_candidates'] as Map<String, dynamic>;
      expect(cands, isNotEmpty);
      for (final list in cands.values) {
        for (final c in (list as List).cast<Map<String, dynamic>>()) {
          expect(LibraryMeta.byMedia(c['media'] as String), isNotNull, reason: '$c');
        }
      }
      for (final m in (library['borrowed_demos'] as Map<String, dynamic>? ?? const {}).values) {
        expect(LibraryMeta.byMedia(m as String), isNotNull);
      }
    });
    test('the missed matches are library entries now, not fallbacks', () {
      final cands = library['custom_candidates'] as Map<String, dynamic>;
      for (final id in ['Face_Pull', 'One-Legged_Cable_Kickback', 'Side_Leg_Raises', 'Standing_Cable_Wood_Chop']) {
        expect(cands.containsKey(id), isFalse, reason: id);
        expect(LibraryMeta.of(id), isNotNull, reason: id);
      }
    });
  });
}
