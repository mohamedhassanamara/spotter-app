#!/bin/bash
# Makes the images of exercises from their documents: see README.md.
#   images.sh [--check] [--new] [--fast] [--anyway] [documents.yaml …]     no document: all in exercises/
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; root="$(cd "$here/../.." && pwd)"
out="${OUT:-$root/build/exercise_media}"; bin="$root/build/exercise_images_tool"
flags=(); docs=()
for a in "$@"; do case "$a" in --check|--fast|--new|--anyway) flags+=("$a");; --*) echo "I don't know $a"; exit 2;; *) docs+=("$a");; esac; done
[ ${#docs[@]} -gt 0 ] || docs=("$here"/exercises/*.yaml)
mkdir -p "$root/build"
if [ ! -x "$bin" ] || [ -n "$(find "$here/src" -newer "$bin" -name '*.swift')" ]; then
  echo "Building the tool…"; swiftc -O -swift-version 5 -suppress-warnings -o "$bin.new" "$here"/src/*.swift; mv "$bin.new" "$bin"
fi
status=0; "$bin" "$here/body.bin" "$out" "$root/assets/library/library.json" ${flags[@]+"${flags[@]}"} "${docs[@]}" || status=$?
case " ${flags[*]-} " in *" --check "*) ;; *) echo "In $out (open index.html to look through them)";; esac
exit $status
