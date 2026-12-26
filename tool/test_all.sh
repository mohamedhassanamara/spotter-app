#!/bin/bash
# The whole test suite in parts that run side by side (golden tests: `tool/test_all.sh golden`). Logs go to a temporary folder.
# The files are dealt out, each to one part: --total-shards would make every part load every file.
cd "$(dirname "$0")/.." || exit 1
parts=${PARTS:-4}; logs=$(mktemp -d)
if [ "$1" = golden ]; then list=$(ls test/golden/*_test.dart); parts=2; else list=$(find test -name '*_test.dart' | grep -vE 'golden|_sheet_test' | xargs ls -S); fi
# One quick run first: it builds the native library once, so the parts don't race to sign it.
flutter test test/domain/body_map_test.dart > "$logs/warm" 2>&1
for ((i = 0; i < parts; i++)); do
  files=$(printf '%s\n' "$list" | awk -v n="$parts" -v i="$i" 'NR % n == i')
  # shellcheck disable=SC2086
  (sleep "$i"; flutter test --timeout 90s -j 3 $files > "$logs/$i" 2>&1) &
done
wait
cat "$logs"/[0-9]* | grep -E '\[E\]' | sed 's/^.*spotter-app.test.//' | sort -u
for ((i = 0; i < parts; i++)); do grep -E 'All tests passed|Some tests failed' "$logs/$i" | tail -1; done
echo "logs $logs"
