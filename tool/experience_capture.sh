#!/bin/bash
# Host side of the experience tour (integration_test/experience_tour_test.dart): answers the test's request files with real
# simulator screenshots and screen recordings.
#   tool/experience_capture.sh <simulator-id> <folder> &
#   flutter test integration_test/experience_tour_test.dart -d <simulator-id> --dart-define=SHOTS_DIR=<folder>
# Requests (files the test writes into <folder>):
#   .req-<name>        -> <folder>/<name>.png
#   .rec-start-<name>  -> starts recording <folder>/videos/<name>.mp4
#   .rec-stop          -> stops the running recording
#   .quit              -> ends this script
sim="$1"; dir="$2"; mkdir -p "$dir/videos"
rm -f "$dir"/.req-* "$dir"/.rec-start-* "$dir/.rec-stop" "$dir/.quit"
rec_pid=""
stop_rec() {
  if [ -n "$rec_pid" ]; then
    kill -INT "$rec_pid" 2>/dev/null
    wait "$rec_pid" 2>/dev/null
    rec_pid=""
  fi
}
trap 'stop_rec; exit 0' TERM INT
while true; do
  for f in "$dir"/.req-*; do
    [ -e "$f" ] || continue
    name="${f##*/.req-}"
    xcrun simctl io "$sim" screenshot "$dir/$name.png" >/dev/null 2>&1
    rm -f "$f"
  done
  for f in "$dir"/.rec-start-*; do
    [ -e "$f" ] || continue
    name="${f##*/.rec-start-}"
    stop_rec
    xcrun simctl io "$sim" recordVideo --codec h264 --force "$dir/videos/$name.mp4" >/dev/null 2>&1 &
    rec_pid=$!
    sleep 1.2 # the recorder needs a moment before its first frame
    rm -f "$f"
  done
  if [ -e "$dir/.rec-stop" ]; then
    stop_rec
    rm -f "$dir/.rec-stop"
  fi
  if [ -e "$dir/.quit" ]; then
    stop_rec
    rm -f "$dir/.quit"
    exit 0
  fi
  sleep 0.1
done
