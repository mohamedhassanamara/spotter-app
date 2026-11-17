#!/bin/bash
# Re-encodes the tour's recordings to a size that belongs in a repository (H.264, 588 x 1280):
#   tool/experience_videos.sh <folder with .mp4> <docs/experience/videos/before|after>
src="$1"; dst="$2"; mkdir -p "$dst"
for f in "$src"/*.mp4; do
  name=$(basename "$f")
  rm -f "$dst/$name"
  avconvert --preset Preset1280x720 --source "$f" --output "$dst/$name" --replace >/dev/null 2>&1 || cp "$f" "$dst/$name"
done
ls -la "$dst"
