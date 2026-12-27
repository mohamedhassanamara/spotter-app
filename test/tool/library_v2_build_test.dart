// Builds library v2 from the canonical source and writes everything that depends on it.
//
//   LIBRARY_DATASET=<clone of github.com/hasaneyldrm/exercises-dataset at the pinned commit> \
//     flutter test test/tool/library_v2_build_test.dart
//
// Reads: the dataset, tool/library/pins.json (hand decisions for my exercises), tool/library/overrides.json (Library review
// fixes), the before-library-v2 snapshots (test/fixtures/library_v2/sample, and the gitignored real one when present) and
// the id-keyed assets as they were before (test/fixtures/library_v2/before_assets).
// Writes: assets/library/{library.json, id_map.json, thumbs/, gifs/}, the rekeyed id-keyed assets, docs/library/{MIGRATION.md,
// BUILD_REPORT.md, REVIEW.html}.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/library/domain/v2/borrow_candidates.dart';
import 'package:spotter/features/library/domain/v2/library_build.dart';
import 'package:spotter/features/library/domain/v2/library_muscles.dart';

import 'library_v2_inputs.dart';

/// The dataset commit the media is pinned to (`raw.githubusercontent.com/<repo>/<commit>/videos/<file>.gif`).
const datasetRepo = 'hasaneyldrm/exercises-dataset';
const datasetCommit = '7455efae41b330c265e7cd4b78dfa848e7ce5ebd';

const _enc = JsonEncoder.withIndent(' ');
Map<String, dynamic> _json(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
void _write(String path, Object json) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync('${_enc.convert(json)}\n');

/// Bump when library.json changes: installs re-apply the library (and the id map) when it differs from theirs.
const libraryVersion = 1;

void main() {
  final datasetDir = Platform.environment['LIBRARY_DATASET']?.replaceFirst('~', Platform.environment['HOME'] ?? '~');

  test('build library v2', () {
    final dataset = [
      for (final j in jsonDecode(File('$datasetDir/data/exercises.json').readAsStringSync()) as List) DatasetEntry.fromJson(j as Map<String, dynamic>),
    ];
    final snaps = loadSnapshots();
    final snap = snaps.first; // the real database when present
    final refs = collectRefs(snap);
    final primaryRefs = {...refs.keys};
    // The sample's own references count too (its custom exercise and settings).
    for (final s in snaps.skip(1)) {
      for (final r in collectRefs(s).entries) {
        refs.putIfAbsent(r.key, () => r.value);
      }
    }
    final mine = mineOrder(refs);
    final oldById = <String, OldExercise>{};
    for (final s in snaps) {
      for (final o in oldCatalog(s)) {
        oldById.putIfAbsent(o.id, () => o);
      }
    }
    final loads = {for (final s in snaps.reversed) ...oldLoadTypes(s)};

    final pinsJson = _json('tool/library/pins.json')['pins'] as Map<String, dynamic>;
    final pins = {
      for (final MapEntry(:key, value: v as Map<String, dynamic>) in pinsJson.entries)
        key: Pin(media: v['media'] as String?, custom: v['custom'] == true, reason: v['reason'] as String? ?? ''),
    };
    // GIFs that do not exist upstream (tool/library/verify_media.dart): the entry keeps its thumbnail, no animation.
    final missingFile = File('tool/library/missing_gifs.json');
    final missingGifs = missingFile.existsSync() ? {...((_json(missingFile.path)['missing'] as List?) ?? const []).cast<String>()} : <String>{};
    final ovJson = _json('tool/library/overrides.json')['overrides'] as Map<String, dynamic>;
    final overrides = {
      for (final MapEntry(:key, value: v as Map<String, dynamic>) in ovJson.entries)
        key: EntryOverride(
          name: v['name'] as String?,
          primary: v['primary'] == null ? null : Muscle.fromKey(v['primary'] as String),
          rejectGif: v['reject_gif'] == true,
          approve: v['approve'] == true,
          exclude: v['exclude'] == true,
        ),
    };
    final hand = {
      for (final e in (_json('$beforeAssets/exercise_muscles.json')['exercises'] as Map<String, dynamic>).entries)
        e.key: MuscleTargets({for (final w in (e.value as Map<String, dynamic>).entries) ?Muscle.fromKey(w.key): (w.value as num).toDouble()}),
    };

    // Every exercise with data in my database must have a hand decision (exercises I made in the app stay custom).
    final withData = [for (final r in mine) if ((r.sets > 0 || r.inRoutine) && primaryRefs.contains(r.id) && !r.id.startsWith('custom_')) r.id];
    final unpinned = withData.where((id) => !pins.containsKey(id)).toList();
    expect(unpinned, isEmpty, reason: 'exercises with data but no pin in tool/library/pins.json');

    final b = buildLibrary(
      dataset: dataset,
      old: oldById.values.toList(),
      mine: [for (final r in mine) r.id],
      pins: pins,
      overrides: overrides,
      handAuthored: hand,
      oldLoadTypes: loads,
    );
    final byId = {for (final e in b.entries) e.id: e};
    String? newIdOf(String old) => b.idMap[old] ?? (byId.containsKey(old) ? old : null);

    // ---- media: thumbnails for every entry, GIFs for my routine exercises -------------------------------------------
    final thumbs = Directory('assets/library/thumbs');
    final gifs = Directory('assets/library/gifs');
    for (final d in [thumbs, gifs]) {
      if (d.existsSync()) d.deleteSync(recursive: true);
      d.createSync(recursive: true);
    }
    final routineIds = {
      for (final r in mine)
        if (r.inRoutine || r.where.contains('my_routines.json')) ?newIdOf(r.id),
    };
    var thumbBytes = 0, gifBytes = 0, allGifBytes = 0;
    for (final e in b.entries) {
      final f = e.dataset.file;
      thumbBytes += (File('$datasetDir/images/$f.jpg')..copySync('${thumbs.path}/${e.dataset.mediaId}.jpg')).lengthSync();
      final gif = File('$datasetDir/videos/$f.gif');
      allGifBytes += gif.lengthSync();
      if (routineIds.contains(e.id) && !e.rejectGif) {
        gif.copySync('${gifs.path}/${e.dataset.mediaId}.gif');
        gifBytes += gif.lengthSync();
      }
    }
    var datasetGifBytes = 0, datasetThumbBytes = 0;
    for (final d in dataset) {
      datasetGifBytes += File('$datasetDir/videos/${d.file}.gif').lengthSync();
      datasetThumbBytes += File('$datasetDir/images/${d.file}.jpg').lengthSync();
    }

    // ---- customs a fresh install needs: my old library exercises with no faithful v2 entry (routines, history, ranks and the
    // Liftoff map keep pointing at them; on an existing install they are converted in place). Import and app customs make their own.
    final routineCustoms = [
      for (final r in mine)
        if (newIdOf(r.id) == null &&
            (r.inRoutine || r.where.contains('my_routines.json') || (r.sets > 0 && primaryRefs.contains(r.id) && !oldById[r.id]!.isCustom)))
          oldById[r.id]!,
    ];
    final snapRows = {for (final s in snaps) for (final e in s.t('exercises')) e['id'] as String: e};

    // ---- second pass for the fallbacks: similar movements to borrow a demo from (identity stays custom) -------------
    final fallbackRefs = [
      for (final r in mine)
        if (primaryRefs.contains(r.id) &&
            !r.id.startsWith('custom_') &&
            (r.sets > 0 || r.inRoutine || r.where.contains('my_routines.json')) &&
            newIdOf(r.id) == null)
          r,
    ];
    final borrowTargets = [
      for (final e in b.entries)
        if (!e.inReview || e.mine)
          BorrowTarget(id: e.id, media: e.dataset.mediaId, name: e.name, datasetName: e.dataset.name, datasetEquipment: e.dataset.equipment, gear: e.named.gear),
    ];
    final candidates = <String, List<BorrowMatch>>{};
    for (final r in fallbackRefs) {
      final o = oldById[r.id]!;
      // My names too ("Chest Supported T-Bar Row" says more than "Lying T-Bar Row"); all names score together.
      candidates[r.id] = borrowCandidates(names: [o.name, ...r.names, ...r.liftoffNames], equipment: o.equipment, library: borrowTargets);
    }
    final ovBorrowed = ((_json('tool/library/overrides.json')['borrowed_demos'] as Map<String, dynamic>?) ?? const {});
    final byMediaId = {for (final e in b.entries) e.dataset.mediaId: e};
    final borrowed = <String, String>{
      for (final e in ovBorrowed.entries)
        if (e.value is String && byMediaId.containsKey(e.value) && fallbackRefs.any((r) => r.id == e.key)) e.key: e.value as String,
    };

    // ---- library.json ----------------------------------------------------------------------------------------------
    Map<String, Object?> entryJson(LibraryEntry e) => {
          'id': e.id,
          'media': e.dataset.mediaId,
          'file': e.dataset.file,
          'name': e.name,
          if (e.aliases.isNotEmpty) 'aliases': (e.aliases.toList()..sort()),
          // My exercises keep the equipment they had (it sets their increments, and bodyweight-ness for ranks).
          'equipment': e.mine && oldById.containsKey(e.id) ? oldById[e.id]!.equipment : appEquipment(e.dataset.equipment),
          'gear': e.named.gear,
          'load': e.loadType.name,
          'mechanic': e.mechanic,
          'primary': datasetWordsFor(e.targets.primary),
          'secondary': datasetWordsFor(e.targets.secondary.difference(e.targets.primary)),
          'targets': {for (final m in e.targets.ranked) m.key.key: m.value},
          'instructions': e.dataset.steps,
          'source_name': e.dataset.name,
          'source_equipment': e.dataset.equipment,
          'source_target': e.dataset.target,
          'body_part': e.dataset.bodyPart,
          if (e.inReview) 'review': e.problems,
          if (e.mine) 'mine': true,
          if (routineIds.contains(e.id)) 'routine': true,
          if (e.handAuthored) 'hand': true,
          if (e.rejectGif) 'reject_gif': true,
          if (missingGifs.contains(e.dataset.mediaId)) 'no_gif': true,
          if (routineIds.contains(e.id) && !e.rejectGif && !missingGifs.contains(e.dataset.mediaId)) 'gif_bundled': true,
          if (e.merged.isNotEmpty) 'merged': [for (final m in e.merged) {'media': m.mediaId, 'file': m.file, 'name': m.name}],
        };
    final library = {
      'schema_version': 1,
      'version': libraryVersion,
      'source': {
        'repo': 'https://github.com/$datasetRepo',
        'commit': datasetCommit,
        'data_license': 'MIT (exercise data: names, categories, equipment, targets, instructions) © 2026 Hasan Emir Yıldırım',
        'media_credit': '© Gym visual — https://gymvisual.com/',
        'media_terms': 'Media © Gym visual, redistributed in the dataset with the rights holder\'s permission at 180×180; not covered by the MIT license. See docs/library/LICENSES.md.',
      },
      'media_base': 'https://raw.githubusercontent.com/$datasetRepo/$datasetCommit/',
      'exercises': [for (final e in b.entries) entryJson(e)],
      'custom_candidates': {
        for (final e in candidates.entries)
          e.key: [for (final c in e.value) {'media': c.media, 'name': c.name, 'score': c.score, 'why': c.why}],
      },
      'borrowed_demos': borrowed,
      'customs': [
        for (final o in routineCustoms)
          {
            'id': o.id,
            'name': o.name,
            'equipment': o.equipment,
            'mechanic': o.mechanic,
            'primary': jsonDecode(snapRows[o.id]?['primary_muscles'] as String? ?? '[]'),
            'secondary': jsonDecode(snapRows[o.id]?['secondary_muscles'] as String? ?? '[]'),
          },
      ],
    };
    _write('assets/library/library.json', library);
    _write('assets/library/id_map.json', {
      'schema_version': 1,
      'description': 'Library v2 migration: old exercise id -> the v2 id it now lives under (its history, routines and settings move there). '
          'An old id that is not here and not in library.json has no v2 equivalent: it becomes a custom exercise when it has data, else it is removed.',
      'map': Map.fromEntries(b.idMap.entries.toList()..sort((a, b) => a.key.compareTo(b.key))),
    });

    // ---- rekeyed id-keyed assets -----------------------------------------------------------------------------------
    String rekey(String id) => b.idMap[id] ?? id;
    final muscles = _json('$beforeAssets/exercise_muscles.json');
    final mOut = <String, dynamic>{};
    for (final e in (muscles['exercises'] as Map<String, dynamic>).entries) {
      final k = rekey(e.key);
      if (k == e.key || !mOut.containsKey(k)) mOut[k] = e.value; // the survivor's own row wins
    }
    _write('assets/exercise_muscles.json', {...muscles, 'exercises': mOut});

    final standards = _json('$beforeAssets/strength_standards.json');
    for (final s in standards['standards'] as List) {
      final m = s as Map<String, dynamic>;
      m['exercise_ids'] = {for (final id in (m['exercise_ids'] as List? ?? const [])) rekey(id as String)}.toList();
    }
    _write('assets/strength_standards.json', standards);

    final edb = _json('$beforeAssets/edb_v2_map.json');
    final eOut = <String, dynamic>{};
    for (final e in (edb['mappings'] as Map<String, dynamic>).entries) {
      final k = rekey(e.key);
      if (k == e.key || !eOut.containsKey(k)) eOut[k] = e.value;
    }
    _write('assets/edb_v2_map.json', {...edb, 'mappings': eOut});

    final liftoff = _json('$beforeAssets/liftoff_name_map.json');
    final lOut = <String, dynamic>{};
    for (final e in (liftoff['map'] as Map<String, dynamic>).entries) {
      final v = e.value;
      if (v is String) {
        lOut[e.key] = rekey(v);
      } else if (v is Map<String, dynamic>) {
        final m = {...v};
        if (m['id'] is String) m['id'] = rekey(m['id'] as String);
        if (m['by_weight'] is List) {
          m['by_weight'] = [for (final w in m['by_weight'] as List) {...(w as Map<String, dynamic>), if (w['id'] is String) 'id': rekey(w['id'] as String)}];
        }
        // A custom the library now has: map to it instead of creating the custom.
        final customId = 'liftoff_${e.key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '')}';
        final now = newIdOf(customId);
        if (m.containsKey('custom') && now != null) {
          m.remove('custom');
          m['id'] = now;
        }
        lOut[e.key] = m.keys.length == 1 && m.containsKey('id') ? m['id'] : m;
      }
    }
    _write('assets/liftoff_name_map.json', {...liftoff, 'map': lOut});

    final routines = _json('$beforeAssets/programs/my_routines.json');
    for (final r in routines['routines'] as List) {
      for (final e in (r as Map<String, dynamic>)['exercises'] as List) {
        final m = e as Map<String, dynamic>;
        m['exercise_id'] = rekey(m['exercise_id'] as String);
      }
    }
    _write('assets/programs/my_routines.json', routines);

    // ---- docs --------------------------------------------------------------------------------------------------------
    Directory('docs/library').createSync(recursive: true);
    String mib(int b) => '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
    String cell(Object? s) => (s == null || '$s'.isEmpty ? '–' : '$s').replaceAll('|', '/');

    // MIGRATION.md: every exercise with data.
    final mig = StringBuffer()
      ..writeln('# Library v2 migration')
      ..writeln()
      ..writeln('Every exercise referenced by my data (history including the Liftoff import, routines and program slots, PRs and ranks, '
          'rank toggles, per-exercise equipment, weight steps and max loads, form resets, ego flags, media picks, Jeff video links, '
          'the Liftoff name map, hand-authored muscles and strength standards) → its library v2 exercise. '
          'Generated by `test/tool/library_v2_build_test.dart` from `tool/library/pins.json` (one reviewed decision per exercise: '
          '**same movement and same equipment, otherwise custom**).')
      ..writeln()
      ..writeln('History values never change: only the exercise id a row points to. When two of my exercises become one, their '
          'histories merge (each session keeps its date and its own name for the exercise).')
      ..writeln()
      ..writeln('Sets = working sets in my Liftoff export (sessions logged in the app since are on the phone and move the same way).')
      ..writeln()
      ..writeln('| Old exercise (id) | My names | Sets | Routine | → v2 exercise (id) | Source entry (GIF) | Method | Note |')
      ..writeln('|---|---|---|---|---|---|---|---|');
    final customs = <Ref>[];
    final merges = <String, List<String>>{};
    for (final r in mine) {
      // My data only: the real database (the sample's synthetic Liftoff rows aside) and not the customs I made in the app.
      if (!primaryRefs.contains(r.id) || r.id.startsWith('custom_')) continue;
      if (r.sets == 0 && !r.inRoutine && !r.where.contains('my_routines.json')) continue;
      final o = oldById[r.id]!;
      final nid = newIdOf(r.id);
      final e = nid == null ? null : byId[nid];
      if (e == null) customs.add(r);
      if (nid != null && nid != r.id) (merges[nid] ??= []).add(r.id);
      final method = b.matches[r.id] ?? '';
      mig.writeln('| ${cell(o.name)} (`${r.id}`) | ${cell((r.names.toSet()..remove(o.name)).join('; '))} | ${r.sets} | ${r.inRoutine ? 'yes' : ''} | '
          '${e == null ? '**custom** (`${r.id}`)' : '${e.name} (`${e.id}`)'} | ${e == null ? '–' : '${e.dataset.name} (`${e.dataset.mediaId}`)'} | '
          '${method.replaceAll(' (same id)', '')}${nid != null && nid != r.id ? ', **merged**' : ''} | ${cell(pins[r.id]?.reason)} |');
    }
    mig
      ..writeln()
      ..writeln('## Fallbacks to custom (${customs.length})')
      ..writeln()
      ..writeln('No entry of the source is the same movement on the same equipment. They keep their id, name, history and settings, '
          'become custom exercises, and show the generated muscle silhouette.')
      ..writeln();
    for (final r in customs) {
      mig.writeln('- **${oldById[r.id]!.name}** (`${r.id}`, ${r.sets} sets${r.inRoutine ? ', in a routine' : ''}): ${pins[r.id]?.reason ?? ''}');
    }
    mig
      ..writeln()
      ..writeln('## Merged histories')
      ..writeln();
    final mergedMine = merges.entries.where((m) => m.value.any((id) => (refs[id]?.sets ?? 0) > 0)).toList();
    if (mergedMine.isEmpty) mig.writeln('None.');
    for (final m in mergedMine) {
      mig.writeln('- ${m.value.map((id) => '`$id` (${refs[id]?.sets ?? 0} sets)').join(', ')} → **${byId[m.key]!.name}** (`${m.key}`, ${refs[m.key]?.sets ?? 0} sets of its own)');
    }
    mig
      ..writeln()
      ..writeln('## Load types')
      ..writeln()
      ..writeln('My exercises keep the load type they had (so weight steps, plate maths and suggestions do not change with the new names). '
          'Other entries get theirs from the equipment: Smith machine and sleds plate-loaded on both sides, T-bar and landmine one side, '
          'assisted machines negative assistance, lever machines a pin stack unless the movement is a plate-loaded classic (leg press, hack squat).')
      ..writeln()
      ..writeln('## The rest of the old library')
      ..writeln()
      ..writeln('${b.idMap.length} old ids map to a v2 exercise (`assets/library/id_map.json`, used at startup for anything the phone has that this '
          'snapshot does not). Old library entries with no v2 equivalent and no data are removed; with data (on the phone, not seen here) they become custom.');
    File('docs/library/MIGRATION.md').writeAsStringSync(mig.toString());

    // BUILD_REPORT.md: totals, merges, review queue, exclusions, media.
    final listed = b.entries.where((e) => e.listed).length;
    final review = b.entries.where((e) => e.inReview).toList();
    final dupClusters = b.clusters.where((c) => c.merged.isNotEmpty).toList();
    final rep = StringBuffer()
      ..writeln('# Library v2 build report')
      ..writeln()
      ..writeln('Source: [$datasetRepo](https://github.com/$datasetRepo) at `$datasetCommit` (${dataset.length} exercises).')
      ..writeln()
      ..writeln('| | |')
      ..writeln('|---|---|')
      ..writeln('| Source entries | ${dataset.length} |')
      ..writeln('| Excluded (not loggable strength work) | ${b.excluded.length} (cardio ${b.excluded.where((x) => x.$2 == 'cardio').length}, stretches and poses ${b.excluded.where((x) => x.$2 == 'stretch').length}) |')
      ..writeln('| Duplicates merged | ${dupClusters.fold<int>(0, (a, c) => a + c.merged.length)} entries into ${dupClusters.length} |')
      ..writeln('| Library entries | ${b.entries.length} |')
      ..writeln('| … listed in the library | $listed |')
      ..writeln('| … in the review queue | ${review.length} (${review.where((e) => e.mine).length} of them mine, listed anyway) |')
      ..writeln('| My exercises → v2 | ${withData.length} (${customs.length} fall back to custom) |')
      ..writeln('| Thumbnails bundled | ${b.entries.length} files, ${mib(thumbBytes)} |')
      ..writeln('| GIFs bundled (routine exercises) | ${gifs.listSync().length} files, ${mib(gifBytes)} |')
      ..writeln('| GIFs downloaded on first view | ${b.entries.length - gifs.listSync().length} files, ${mib(allGifBytes - gifBytes)} (pinned commit, kept permanently) |')
      ..writeln('| Whole source media | GIFs ${mib(datasetGifBytes)}, thumbnails ${mib(datasetThumbBytes)} |')
      ..writeln()
      ..writeln('## Duplicate merges (${dupClusters.length})')
      ..writeln()
      ..writeln('Same movement, equipment and variant once presentation markers (v. 2, male/female model, back/side view) are removed. '
          'The plain entry\'s GIF is kept; the others\' names become aliases.')
      ..writeln()
      ..writeln('| Kept (GIF) | Merged into it |')
      ..writeln('|---|---|');
    final bySrc = {for (final d in dataset) d.sourceId: d};
    for (final c in dupClusters) {
      final k = bySrc[c.keeper.sourceId]!;
      rep.writeln('| ${c.keeper.named.name} — `${k.name}` (`${k.mediaId}`) | ${c.merged.map((m) => '`${bySrc[m.sourceId]!.name}` (`${bySrc[m.sourceId]!.mediaId}`)').join('<br>')} |');
    }
    rep
      ..writeln()
      ..writeln('## Review queue (${review.length})')
      ..writeln()
      ..writeln('Failing a validation rule (one primary muscle consistent with the movement). Not listed in the library until fixed or '
          'approved in Settings → Debug → Library review (fixes go to `tool/library/overrides.json`).')
      ..writeln()
      ..writeln('| Exercise | Source (target) | Problem |')
      ..writeln('|---|---|---|');
    for (final e in review) {
      rep.writeln('| ${e.name}${e.mine ? ' **(mine)**' : ''} | `${e.dataset.name}` (${e.dataset.target}) | ${e.problems.join('; ')} |');
    }
    rep
      ..writeln()
      ..writeln('## Excluded (${b.excluded.length})')
      ..writeln()
      ..writeln(b.excluded.map((x) => '`${x.$1.name}` (${x.$2})').join(', '));
    File('docs/library/BUILD_REPORT.md').writeAsStringSync(rep.toString());

    File('docs/library/REVIEW.html').writeAsStringSync(reviewHtml(b, routineIds: routineIds, refs: refs,
        fallbacks: [for (final r in fallbackRefs) (ref: r, old: oldById[r.id]!, candidates: candidates[r.id]!, borrowed: borrowed[r.id])]));

    // FALLBACK_CANDIDATES.md: the second pass, routine exercises first.
    final fb = StringBuffer()
      ..writeln('# Fallback exercises: similar movements for a borrowed demo')
      ..writeln()
      ..writeln('The ${fallbackRefs.length} exercises below have no library entry with the same movement on the same equipment, so they stay '
          'custom exercises with their own id, history, muscles and ranks. A second pass (dataset vocabulary plus movement synonyms: '
          'skullcrusher ↔ lying triceps extension, hip thrust ↔ glute bridge, face pull ↔ rear delt row, pendulum ↔ hack/lever squat, '
          'walking lunge ↔ lunge …) lists the 3 closest library exercises. One can be approved as a **borrowed demo**, shown on the '
          'exercise page as "Similar movement"; nothing is shown until it is approved in Library review (saved to '
          '`tool/library/overrides.json` → `borrowed_demos`). Generated by `test/tool/library_v2_build_test.dart`.')
      ..writeln()
      ..writeln('Score: shared movement family 45%, shared words 35%, same equipment family 20%.')
      ..writeln();
    // Fallbacks the second pass found to be missed matches (same movement and equipment under another name): pinned.
    final secondPass = [for (final e in pinsJson.entries) if (((e.value as Map)['reason'] as String? ?? '').startsWith('second pass:')) e];
    if (secondPass.isNotEmpty) {
      fb
        ..writeln('## Missed matches, now library mappings')
        ..writeln()
        ..writeln('The second pass found these former fallbacks under another name in the dataset (same movement, same equipment; '
            'GIF checked). They are pinned in `tool/library/pins.json`, so they migrate like any other match: their own id is '
            'kept, history and set values are unchanged.')
        ..writeln()
        ..writeln('| My exercise | Library entry | Source entry | Why |')
        ..writeln('|---|---|---|---|');
      for (final e in secondPass) {
        final media = (e.value as Map)['media'] as String;
        final lib = byMediaId[media]!;
        fb.writeln('| ${oldById[e.key]?.name ?? e.key} (`${e.key}`) | <img src="../../assets/library/thumbs/$media.jpg" width="72"> ${lib.name} | '
            '`${lib.dataset.name}` (${lib.dataset.equipment}) | ${((e.value as Map)['reason'] as String).substring('second pass: '.length)} |');
      }
      fb.writeln();
    }
    for (final r in fallbackRefs) {
      final o = oldById[r.id]!;
      fb
        ..writeln('## ${o.name} (`${r.id}`)${r.inRoutine ? ' · in my routines' : ''}')
        ..writeln()
        ..writeln('${r.sets} sets · ${o.equipment ?? 'no equipment listed'} · my names: ${(r.names.toSet()..remove(o.name)).join('; ').ifEmpty('–')} · '
            'why custom: ${pins[r.id]?.reason ?? '–'}${borrowed[r.id] != null ? ' · **borrowed demo approved: ${byMediaId[borrowed[r.id]]!.name}**' : ''}')
        ..writeln()
        ..writeln('| # | Candidate | Source entry | Score | Why |')
        ..writeln('|---|---|---|---|---|');
      for (final (i, c) in candidates[r.id]!.indexed) {
        final e = byMediaId[c.media]!;
        fb.writeln('| ${i + 1} | <img src="../../assets/library/thumbs/${c.media}.jpg" width="72"> ${cell(c.name)} (`${c.id}`) | '
            '`${cell(e.dataset.name)}` (${e.dataset.equipment}) | ${c.score.toStringAsFixed(2)} | ${cell(c.why)} |');
      }
      if (candidates[r.id]!.isEmpty) fb.writeln('| – | no similar movement found | | | |');
      fb.writeln();
    }
    File('docs/library/FALLBACK_CANDIDATES.md').writeAsStringSync(fb.toString());

    // ignore: avoid_print
    print('entries ${b.entries.length} listed $listed review ${review.length} excluded ${b.excluded.length} merges ${dupClusters.length} '
        'idMap ${b.idMap.length} customs ${customs.length} thumbs ${mib(thumbBytes)} gifs ${gifs.listSync().length} ${mib(gifBytes)}');
  }, skip: datasetDir == null ? 'set LIBRARY_DATASET to rebuild the library' : false, timeout: const Timeout(Duration(minutes: 5)));
}

/// docs/library/REVIEW.html: every library exercise with its GIF, name, aliases, muscles, equipment and load type.
String reviewHtml(
  LibraryBuild b, {
  required Set<String> routineIds,
  required Map<String, Ref> refs,
  List<({Ref ref, OldExercise old, List<BorrowMatch> candidates, String? borrowed})> fallbacks = const [],
}) {
  String esc(String s) => const HtmlEscape().convert(s);
  String gifUrl(String file) => 'https://raw.githubusercontent.com/$datasetRepo/$datasetCommit/videos/$file.gif';
  final byMedia = {for (final e in b.entries) e.dataset.mediaId: e};
  final fbCards = StringBuffer();
  for (final f in fallbacks) {
    final tags = ['fallback', if (f.ref.inRoutine) 'routine', 'mine'];
    fbCards.writeln('<div class="card wide" data-tags="${tags.join(' ')}" data-text="${esc('${f.old.name} ${f.ref.names.join(' ')}'.toLowerCase())}">'
        '<div class="sil">custom<br>silhouette</div>'
        '<div class="b"><div class="n">${esc(f.old.name)}</div>'
        '<div class="t">${tags.map((t) => '<span class="tag $t">$t</span>').join(' ')} <code>${esc(f.ref.id)}</code> · ${f.ref.sets} sets</div>'
        '<div class="k">Stays custom (own id, history, muscles, ranks). Borrowed demo: '
        '${f.borrowed == null ? '<b>none (silhouette)</b>' : '<b>${esc(byMedia[f.borrowed]!.name)}</b>'} · approve one in the app: Settings → Debug → Library review</div>'
        '<div class="cands">${[
      for (final c in f.candidates)
        '<div class="cand"><img loading="lazy" src="../../assets/library/thumbs/${c.media}.jpg" data-gif="${esc(gifUrl(byMedia[c.media]!.dataset.file))}" alt="">'
            '<div><div class="n2">${esc(c.name)}</div><div class="k">${c.score.toStringAsFixed(2)} · ${esc(c.why)}</div></div></div>',
    ].join()}${f.candidates.isEmpty ? '<div class="k">No similar movement found.</div>' : ''}</div>'
        '</div></div>');
  }
  final sorted = [...b.entries]..sort((a, c) {
      int rank(LibraryEntry e) => routineIds.contains(e.id) ? 0 : (e.mine ? 1 : (e.inReview ? 2 : 3));
      final r = rank(a).compareTo(rank(c));
      return r != 0 ? r : a.name.compareTo(c.name);
    });
  String muscles(MuscleTargets t) => [
        for (final m in t.ranked) '<span class="m ${m.value >= 1 ? 'p' : ''}">${esc(m.key.label)} ${m.value.toStringAsFixed(1)}</span>',
      ].join(' ');
  final cards = StringBuffer();
  for (final e in sorted) {
    final tags = [
      if (routineIds.contains(e.id)) 'routine',
      if (e.mine) 'mine',
      if (e.inReview) 'review',
      if (e.merged.isNotEmpty) 'merged',
      if (e.handAuthored) 'hand',
    ];
    final gif = e.rejectGif
        ? ''
        : routineIds.contains(e.id)
            ? '../../assets/library/gifs/${e.dataset.mediaId}.gif'
            : 'https://raw.githubusercontent.com/$datasetRepo/$datasetCommit/videos/${e.dataset.file}.gif';
    cards.writeln('<div class="card" data-tags="${tags.join(' ')}" data-text="${esc('${e.name} ${e.aliases.join(' ')} ${e.dataset.name}'.toLowerCase())}">'
        '<img loading="lazy" src="../../assets/library/thumbs/${e.dataset.mediaId}.jpg" data-gif="${esc(gif)}" alt="">'
        '<div class="b"><div class="n">${esc(e.name)}</div>'
        '<div class="t">${tags.map((t) => '<span class="tag $t">$t</span>').join(' ')} <code>${esc(e.id)}</code>${refs[e.id] != null && refs[e.id]!.sets > 0 ? ' · ${refs[e.id]!.sets} sets' : ''}</div>'
        '<div class="k">Source: <code>${esc(e.dataset.name)}</code> (${esc(e.dataset.equipment)}; target ${esc(e.dataset.target)})</div>'
        '${e.aliases.isEmpty ? '' : '<div class="k">Aliases: ${esc(e.aliases.join(' · '))}</div>'}'
        '<div class="k">${esc(e.named.gear.isEmpty ? 'Bodyweight' : e.named.gear)} · load ${esc(e.loadType.label)}</div>'
        '<div class="mu">${muscles(e.targets)}</div>'
        '${e.inReview ? '<div class="pr">${esc(e.problems.join('; '))}</div>' : ''}'
        '${e.merged.isEmpty ? '' : '<div class="k">Merged: ${e.merged.map((m) => '<a href="https://raw.githubusercontent.com/$datasetRepo/$datasetCommit/videos/${m.file}.gif" target="_blank">${esc(m.name)}</a>').join(' · ')}</div>'}'
        '</div></div>');
  }
  return '''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Spotter library v2 review</title>
<style>
body{font:14px -apple-system,system-ui,sans-serif;margin:0;background:#111;color:#eee}
header{position:sticky;top:0;background:#1b1b1b;padding:10px 16px;border-bottom:1px solid #333;z-index:1}
header input{font:inherit;padding:6px 10px;border-radius:8px;border:1px solid #444;background:#222;color:#eee;width:260px}
header label{margin-left:14px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:12px;padding:16px}
.card{display:flex;gap:10px;background:#1c1c1c;border:1px solid #2c2c2c;border-radius:12px;padding:10px}
.card img{width:120px;height:120px;border-radius:8px;background:#fff;flex:none;cursor:pointer}
.n{font-weight:700;font-size:15px}.k{color:#aaa;font-size:12px;margin-top:3px}.pr{color:#ff8a80;font-size:12px;margin-top:4px}
.mu{margin-top:4px}.m{display:inline-block;font-size:11px;background:#2a2a2a;border-radius:6px;padding:1px 5px;margin:1px}.m.p{background:#2e7d32}
.tag{font-size:11px;border-radius:6px;padding:1px 6px;background:#333}.tag.routine{background:#1565c0}.tag.mine{background:#6a1b9a}
.tag.review{background:#c62828}.tag.merged{background:#ef6c00}.tag.hand{background:#00838f}.tag.fallback{background:#455a64}
.card.wide{grid-column:span 2}.sil{width:120px;height:120px;border-radius:8px;background:#333;color:#aaa;flex:none;display:flex;align-items:center;justify-content:center;text-align:center;font-size:12px}
.cands{display:flex;gap:8px;margin-top:8px;flex-wrap:wrap}.cand{display:flex;gap:6px;width:250px}.cand img{width:72px;height:72px;border-radius:6px;background:#fff;flex:none;cursor:pointer}.n2{font-weight:600;font-size:13px}
code{font-size:11px;color:#bbb}footer{color:#888;padding:16px;font-size:12px}
</style></head><body>
<header><b>Library v2</b> · ${b.entries.length} exercises · hover or tap a thumbnail to play the GIF
<input id="q" placeholder="Search names and aliases">
<label><input type="radio" name="f" value="" checked> All</label>
<label><input type="radio" name="f" value="mine"> My exercises</label>
<label><input type="radio" name="f" value="review"> Review queue</label>
<label><input type="radio" name="f" value="merged"> Merged</label>
<label><input type="radio" name="f" value="fallback"> Fallbacks (${fallbacks.length})</label>
<span id="count"></span></header>
<div class="grid">
$fbCards$cards</div>
<footer>Exercise data: MIT, © 2026 Hasan Emir Yıldırım (github.com/$datasetRepo @ ${datasetCommit.substring(0, 7)}).
Exercise animations © Gym visual — https://gymvisual.com/</footer>
<script>
const cards=[...document.querySelectorAll('.card')];
function apply(){const q=document.getElementById('q').value.toLowerCase().trim();const f=document.querySelector('input[name=f]:checked').value;let n=0;
for(const c of cards){const ok=(!f||c.dataset.tags.split(' ').includes(f))&&(!q||q.split(/\\s+/).every(w=>c.dataset.text.includes(w)));c.style.display=ok?'':'none';if(ok)n++;}
document.getElementById('count').textContent=' · '+n+' shown';}
document.getElementById('q').addEventListener('input',apply);document.querySelectorAll('input[name=f]').forEach(r=>r.addEventListener('change',apply));
for(const img of document.querySelectorAll('.card img, .cand img')){const still=img.src;const gif=img.dataset.gif;if(!gif)continue;
img.addEventListener('mouseenter',()=>img.src=gif);img.addEventListener('mouseleave',()=>img.src=still);img.addEventListener('click',()=>img.src=img.src===still?gif:still);}
apply();
</script></body></html>
''';
}

extension on String {
  String ifEmpty(String other) => length == 0 ? other : this;
}
