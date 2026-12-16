#!/bin/bash
# Copies the Kenney (CC0) recordings the sound library uses from the packs in
# downloads/ (kenney_impact-sounds.zip, kenney_rpg-audio.zip) into
# assets/audio/kenney/ as WAV, peak-normalized to -1 dBFS (drawKnife and
# the cloth takes are recorded 3–24 dB quieter than the rest). Needs ffmpeg. Then:
#   godot --headless --path . --import
#   godot --headless --path . -s res://tools/make_sfx.gd -- --library
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=assets/audio/kenney
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
unzip -q -o downloads/kenney_impact-sounds.zip -d "$TMP/impact"
unzip -q -o downloads/kenney_rpg-audio.zip -d "$TMP/rpg"
mkdir -p "$OUT"
cp "$TMP/impact/License.txt" "$OUT/License-impact-sounds.txt"
cp "$TMP/rpg/License.txt" "$OUT/License-rpg-audio.txt"
n=0
for f in "$TMP"/impact/Audio/impactMetal_{light,medium,heavy}_00?.ogg \
		"$TMP"/impact/Audio/impactSoft_medium_00?.ogg \
		"$TMP"/impact/Audio/impactWood_heavy_00?.ogg "$TMP"/impact/Audio/impactPlate_heavy_00?.ogg \
		"$TMP"/impact/Audio/footstep_concrete_00?.ogg "$TMP"/rpg/Audio/drawKnife?.ogg \
		"$TMP"/rpg/Audio/cloth*.ogg "$TMP"/rpg/Audio/creak?.ogg; do
	peak=$(ffmpeg -hide_banner -i "$f" -af volumedetect -f null - 2>&1 | sed -n 's/.*max_volume: \([-0-9.]*\) dB.*/\1/p')
	gain=$(echo "-1 - ($peak)" | bc)
	ffmpeg -v error -y -i "$f" -af "volume=${gain}dB" -c:a pcm_s16le "$OUT/$(basename "${f%.ogg}").wav"
	n=$((n + 1))
done
echo "import_kenney: $n takes in $OUT"
