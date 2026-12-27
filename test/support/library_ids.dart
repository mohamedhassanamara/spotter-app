// Tests written before library v2 name exercises by their old ids. The v2 library keeps the ids of the exercises I use and
// gives the others `edbv1_<media>`; assets/library/id_map.json is the same old → new map the on-device migration applies.
import 'dart:convert';
import 'dart:io';

final Map<String, String> _idMap = ((jsonDecode(File('assets/library/id_map.json').readAsStringSync()) as Map<String, dynamic>)['map']
        as Map<String, dynamic>)
    .cast<String, String>();

/// The v2 library id of an exercise known by its pre-v2 [id] (unchanged when it kept its id).
String v2(String id) => _idMap[id] ?? id;

/// Old ids with no data of mine had no v2 id map entry; tests that used them name the v2 entry directly.
const dumbbellHammerCurl = 'edbv1_slDvUAU'; // was Hammer_Curls
const machineMilitaryPress = 'edbv1_CggQhII'; // was Machine_Shoulder_Military_Press
