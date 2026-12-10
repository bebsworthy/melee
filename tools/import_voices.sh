#!/bin/bash
# Copies the vocal takes (MEL-kpbc) the sound library uses from three CC0
# packs on opengameart.org into assets/audio/voice/ as mono WAV: pitched,
# trimmed to the voice, faded, peak-normalized to -1 dBFS. Needs ffmpeg.
# The packs go in downloads/ under these names:
#   oga_15-vocal-male-strain.7z   opengameart.org/content/15-vocal-male-strainhurtpainjump-sounds
#   oga_male-grunt-yelling.zip    opengameart.org/content/male-gruntyelling-sounds
#   oga_zombies-sound-pack.zip    opengameart.org/content/zombies-sound-pack
# Then:
#   godot --headless --path . --import
#   godot --headless --path . -s res://tools/make_sfx.gd -- --library
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=assets/audio/voice
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT" "$TMP/strain" "$TMP/yell" "$TMP/zombie"
tar -xf downloads/oga_15-vocal-male-strain.7z -C "$TMP/strain"
unzip -q -o downloads/oga_male-grunt-yelling.zip -d "$TMP/yell"
unzip -q -o downloads/oga_zombies-sound-pack.zip -d "$TMP/zombie"
rm -rf "$TMP"/*/__MACOSX

# event  pitch  pack  takes... (one speaker per character; the player's death
# is the yelling pack's third voice: the strain pack has no long take)
TAKES="
vox_player_effort  0.88  strain  slightscream-01 slightscream-03 slightscream-08 slightscream-11 slightscream-14
vox_player_heavy   0.84  strain  slightscream-05 slightscream-06 slightscream-09 slightscream-10
vox_player_hurt    0.90  strain  slightscream-02 slightscream-04 slightscream-07 slightscream-12 slightscream-13
vox_player_death   0.88  yell    3yell8 3yell10 3yell12
vox_knight_heavy   0.82  yell    yell7 yell12 yell13
vox_knight_hurt    0.82  yell    yell3 yell6 yell8
vox_knight_death   0.80  yell    yell2 yell4 yell5
vox_hollow_heavy   0.95  zombie  zombie-8 zombie-10 zombie-12 zombie-13
vox_hollow_hurt    1.00  zombie  zombie-3 zombie-5 zombie-6 zombie-7
vox_hollow_death   0.90  zombie  zombie-16 zombie-17 zombie-18
"
peak_gain() {
	ffmpeg -hide_banner -i "$1" -af volumedetect -f null - 2>&1 | sed -n 's/.*max_volume: \([-0-9.]*\) dB.*/\1/p' \
		| awk '{ printf "%.2f", -1 - $1 }'
}
n=0
while read -r id pitch pack takes; do
	[ -n "$id" ] || continue
	i=0
	for t in $takes; do
		src=$(find "$TMP/$pack" -name "$t.wav" -o -name "$t.flac" | head -1)
		ffmpeg -v error -y -i "$src" -ac 1 -c:a pcm_s24le \
			-af "aresample=44100,asetrate=44100*$pitch,aresample=44100,highpass=f=70,volume=-6dB" "$TMP/a.wav"
		ffmpeg -v error -y -i "$TMP/a.wav" -af "volume=$(peak_gain "$TMP/a.wav")dB,\
silenceremove=start_periods=1:start_threshold=-24dB:start_silence=0.01,afade=t=in:d=0.004,\
areverse,silenceremove=start_periods=1:start_threshold=-38dB,afade=t=in:d=0.04,areverse" -c:a pcm_s16le "$OUT/${id}_$i.wav"
		i=$((i + 1))
		n=$((n + 1))
	done
done <<< "$TAKES"
echo "import_voices: $n takes in $OUT"
