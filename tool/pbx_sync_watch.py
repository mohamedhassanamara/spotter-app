#!/usr/bin/env python3
"""Keeps ios/Runner.xcodeproj in step with the Swift files on disk for the SpotterWatch target (App/ and Core/ folders)
and the phone's WatchBridge files. Run after adding or removing a Swift file there: python3 tool/pbx_sync_watch.py"""
import hashlib, os, re, sys

ROOT = os.path.join(os.path.dirname(__file__), '..', 'ios')
P = os.path.join(ROOT, 'Runner.xcodeproj', 'project.pbxproj')
s = open(P).read()

def ident(prefix, path):
    return prefix + hashlib.sha1(path.encode()).hexdigest()[:20].upper()

# --- Watch target -------------------------------------------------------------------------------
GROUPS = {'App': 'AB5700000000000000000019', 'Core': 'AB570000000000000000001A'}
WATCH_SOURCES = 'AB570000000000000000001C'

# Drop every Swift reference of the Watch groups (old hand-made ids and generated ones).
s = re.sub(r'\t\tAB5[0-9A-F]{21} /\* [^*]*\.swift in Sources \*/ = \{isa = PBXBuildFile;[^\n]*\n', '', s)
s = re.sub(r'\t\tAB5[0-9A-F]{21} /\* [^*]*\.swift \*/ = \{isa = PBXFileReference;[^\n]*\n', '', s)

files = {g: sorted(f for f in os.listdir(os.path.join(ROOT, 'SpotterWatch', g)) if f.endswith('.swift')) for g in GROUPS}
build_lines, ref_lines, src = [], [], []
for g, names in files.items():
    kids = []
    for n in names:
        rel = f'SpotterWatch/{g}/{n}'
        ref, bf = ident('AB58', rel), ident('AB59', rel)
        ref_lines.append(f'\t\t{ref} /* {n} */ = {{isa = PBXFileReference; includeInIndex = 1; lastKnownFileType = sourcecode.swift; path = {n}; sourceTree = "<group>"; }};\n')
        build_lines.append(f'\t\t{bf} /* {n} in Sources */ = {{isa = PBXBuildFile; fileRef = {ref} /* {n} */; }};\n')
        kids.append(f'\t\t\t\t{ref} /* {n} */,\n')
        src.append(f'\t\t\t\t{bf} /* {n} in Sources */,\n')
    s = re.sub(r'(\t\t%s /\* %s \*/ = \{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = \(\n)(.*?)(\t\t\t\);)' % (GROUPS[g], g), lambda m: m.group(1) + ''.join(kids) + m.group(3), s, flags=re.S)
s = re.sub(r'(\t\t%s /\* Sources \*/ = \{\n\t\t\tisa = PBXSourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = \(\n)(.*?)(\t\t\t\);)' % WATCH_SOURCES, lambda m: m.group(1) + ''.join(src) + m.group(3), s, flags=re.S)
s = s.replace('/* Begin PBXBuildFile section */\n', '/* Begin PBXBuildFile section */\n' + ''.join(build_lines), 1)
s = s.replace('/* Begin PBXFileReference section */\n', '/* Begin PBXFileReference section */\n' + ''.join(ref_lines), 1)

# --- Phone: ios/Runner/*.swift that are not in the project yet (WatchBridge and friends) --------
RUNNER_GROUP = re.search(r'\t\t(\w{24}) /\* Runner \*/ = \{\n\t\t\tisa = PBXGroup;', s).group(1)
RUNNER_SOURCES = re.search(r'\t\t(\w{24}) /\* Sources \*/ = \{\n\t\t\tisa = PBXSourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = \(\n(?:(?!\t\t\t\);)[^\n]*\n)*?[^\n]*CardioHealthBridge.swift in Sources', s).group(1)
for n in sorted(f for f in os.listdir(os.path.join(ROOT, 'Runner')) if f.endswith('.swift')):
    if f'path = {n};' in s:
        continue
    rel = f'Runner/{n}'
    ref, bf = ident('AB5A', rel), ident('AB5B', rel)
    s = s.replace('/* Begin PBXBuildFile section */\n', f'/* Begin PBXBuildFile section */\n\t\t{bf} /* {n} in Sources */ = {{isa = PBXBuildFile; fileRef = {ref} /* {n} */; }};\n', 1)
    s = s.replace('/* Begin PBXFileReference section */\n', f'/* Begin PBXFileReference section */\n\t\t{ref} /* {n} */ = {{isa = PBXFileReference; includeInIndex = 1; lastKnownFileType = sourcecode.swift; path = {n}; sourceTree = "<group>"; }};\n', 1)
    s = re.sub(r'(\t\t%s /\* Runner \*/ = \{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = \(\n)' % RUNNER_GROUP, lambda m: m.group(1) + f'\t\t\t\t{ref} /* {n} */,\n', s, count=1)
    s = re.sub(r'(\t\t%s /\* Sources \*/ = \{\n\t\t\tisa = PBXSourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = \(\n)' % RUNNER_SOURCES, lambda m: m.group(1) + f'\t\t\t\t{bf} /* {n} in Sources */,\n', s, count=1)
    print('added to Runner:', n)

open(P, 'w').write(s)
