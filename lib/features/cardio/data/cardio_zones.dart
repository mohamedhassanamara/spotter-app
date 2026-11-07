import '../domain/modality.dart';
import '../domain/zones.dart';
import 'cardio_settings.dart';
import 'cardio_snapshot.dart';

/// Zones for a session on [m] (the bike's sit lower).
HrZones zonesFor(CardioSnapshot snap, CardioSettings settings, CardioModality m) =>
    snap.zones(bike: m == CardioModality.bike, bikeOffset: settings.bikeOffsetBpm);
