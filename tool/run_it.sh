#!/bin/zsh
# Usage: SIM=<udid of a throwaway simulator> tool/run_it.sh out.txt test1 test2 ... : runs integration tests one by one.
# They delete the app's data, and the app has the same id as the one people use: never point SIM at a simulator (or phone) whose data matters.
[ -n "$SIM" ] || { echo "Set SIM to the udid of a simulator made for tests; its Spotter data is deleted."; exit 1; }
cd "$(dirname "$0")/.."; out=$1; shift
: > $out
for t in "$@"; do
  r=$(flutter test integration_test/$t.dart -d "$SIM" --dart-define=REPO=$PWD 2>&1)
  if echo "$r" | grep -q "All tests passed"; then echo "PASS $t" >> $out; else echo "FAIL $t" >> $out; echo "$r" | grep -A8 "Timed out\|Expected\|EXCEPTION" | head -14 >> $out; fi
done
echo DONE >> $out
