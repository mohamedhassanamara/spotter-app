#!/bin/zsh
# Usage: tool/run_it.sh out.txt test1 test2 ... : runs integration tests one by one on the booted simulator.
out=$1; shift
: > $out
for t in "$@"; do
  r=$(flutter test integration_test/$t.dart -d 064AB2FC-8E2E-49DB-9F6B-1D3CCBF76606 --dart-define=SHOTS_DIR=/Users/hassan/IdeaProjects/spotter-app/docs/screenshots/cardio-run 2>&1)
  if echo "$r" | grep -q "All tests passed"; then echo "PASS $t" >> $out; else echo "FAIL $t" >> $out; echo "$r" | grep -A8 "Timed out\|Expected\|EXCEPTION" | head -14 >> $out; fi
done
echo DONE >> $out
