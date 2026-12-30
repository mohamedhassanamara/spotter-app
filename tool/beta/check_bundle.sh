#!/bin/bash
# Looks inside a built app (not the source) for anything testers must not receive.
# Usage: tool/beta/check_bundle.sh build/ios/iphoneos/Runner.app
app="${1:?path to a built .app}"
[ -d "$app" ] || { echo "no app at $app"; exit 2; }
bad=0
fail() { echo "FAIL  $1"; bad=1; }

files=$(find "$app" -type f)
for pattern in 'min_max' 'my_routines' 'edb_v2_map' 'library/gifs' 'library/thumbs' 'liftoff_.*\.csv' 'secrets' '\.pdf$' 'fixtures' '\.env' '\.gif$'; do
  hit=$(printf '%s\n' "$files" | grep -iE "$pattern" | head -3)
  [ -n "$hit" ] && fail "file matching $pattern: $hit"
done

# Text inside the assets and the compiled code.
words=('gymvisual' 'exercisedb' 'Nippard' 'min-max program' 'rapidapi' 'x-rapidapi-key' 'BEGIN PRIVATE KEY' 'hassanamara' '/Users/')
for w in "${words[@]}"; do
  hit=$(grep -rlaiF -- "$w" "$app/Frameworks/App.framework" 2>/dev/null | head -3)
  [ -n "$hit" ] && fail "text \"$w\" in: $hit"
done

[ -f "$app/PrivacyInfo.xcprivacy" ] || fail "no privacy manifest"
/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist" | grep -q '^com\.hassan\.spotter$' || fail "wrong bundle id"
du -sh "$app" | cut -f1 | sed 's/^/size  /'
[ $bad = 0 ] && echo "OK    nothing private in the bundle"
exit $bad
