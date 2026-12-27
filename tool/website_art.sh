#!/bin/bash
# The website's emblems, badges, Spotters and seasons (website/public) from the app's own painters, and its screenshots from the app with
# the demo data. Needs a python with Pillow: PYTHON=/path/to/python tool/website_art.sh [art|shots]
set -e
cd "$(dirname "$0")/.."; out=$(mktemp -d); py=${PYTHON:-python3}; what=${1:-all}
if [ "$what" != shots ]; then WEBSITE_ART=$out/art flutter test test/tool/website_art_test.dart; fi
if [ "$what" != art ]; then WEBSITE=1 LOOK=$out/shots flutter test test/shots/website_shots_test.dart; fi
"$py" tool/website_art.py "$out" website/public
