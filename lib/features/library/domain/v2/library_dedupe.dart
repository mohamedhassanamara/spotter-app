/// Library v2 dedupe: entries of the source that are the same exercise merge into one (best GIF kept, the others' names
/// become aliases); real variants stay separate.
///
/// Two entries are the same exercise when their normalised movement, equipment and meaningful variant are equal, i.e. when
/// the naming convention gives them the same name once presentation markers ("v. 2", "(male)", "(female)", "(back pov)")
/// are removed. Variant words (incline, single-arm, close-grip, seated, standing…) are part of the name, so variants never
/// collide.
library;

import 'library_naming.dart';

/// One entry going into dedupe.
class DedupeItem {
  const DedupeItem({required this.sourceId, required this.named});

  /// The dataset id ("0025").
  final String sourceId;
  final NamedExercise named;
}

/// The cluster key: equipment + normalised movement + variant (= the conventional name, lower case, markers removed).
String clusterKey(NamedExercise n) => '${n.gear.toLowerCase()}|${n.name.toLowerCase()}';

/// A cluster: the kept entry first.
class DedupeCluster {
  const DedupeCluster(this.items);
  final List<DedupeItem> items;
  DedupeItem get keeper => items.first;
  List<DedupeItem> get merged => items.sublist(1);
}

int _markerRank(String marker) {
  final i = presentationMarkers.indexOf(marker);
  return i < 0 ? presentationMarkers.length : i;
}

/// Clusters [items]; within a cluster the plain entry wins over (male) / (female) / v. 2 / POV, then the lowest id.
List<DedupeCluster> dedupe(Iterable<DedupeItem> items) {
  final groups = <String, List<DedupeItem>>{};
  for (final i in items) {
    (groups[clusterKey(i.named)] ??= []).add(i);
  }
  return [
    for (final g in groups.values)
      DedupeCluster(g.toList()
        ..sort((a, b) {
          final c = _markerRank(a.named.marker).compareTo(_markerRank(b.named.marker));
          return c != 0 ? c : a.sourceId.compareTo(b.sourceId);
        })),
  ]..sort((a, b) => a.keeper.sourceId.compareTo(b.keeper.sourceId));
}
