#!/bin/bash
# photo.sh <page.html> <out.png> <width> <height>: a page as a picture (transparent where nothing is drawn), with any Chromium browser.
browser="${BROWSER_APP:-/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge}"
profile=$(mktemp -d)
rm -f "$2"
"$browser" --headless=new --disable-gpu --no-first-run --user-data-dir="$profile" --allow-file-access-from-files --hide-scrollbars \
  --default-background-color=00000000 --window-size="$3,$4" --screenshot="$2" "file://$1" >/dev/null 2>&1 &
pid=$!
for _ in $(seq 1 60); do [ -s "$2" ] && break; sleep 1; done
sleep 1
kill $pid 2>/dev/null
rm -rf "$profile"
[ -s "$2" ]
