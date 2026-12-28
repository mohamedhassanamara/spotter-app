#!/bin/bash
# Draws every app icon again: the emblems from the app's own painter, the rest from draw.py. Needs a Chromium browser and Python with
# Pillow (PYTHON=…). Usage, from the repo's root: tool/app_icons/make.sh
set -e
here=tool/app_icons
work=$(mktemp -d)
OUT="$work" flutter test "$here/emblems_test.dart" >/dev/null
export PYTHONDONTWRITEBYTECODE=1
"${PYTHON:-python3}" "$here/draw.py" "$work"
"$here/photo.sh" "$work/whole.html" "$work/whole.png" 5120 6144
"$here/photo.sh" "$work/ground.html" "$work/ground.png" 2160 864
"$here/photo.sh" "$work/front.html" "$work/front.png" 2160 2592
"${PYTHON:-python3}" "$here/export.py" "$work"
rm -rf "$work"
