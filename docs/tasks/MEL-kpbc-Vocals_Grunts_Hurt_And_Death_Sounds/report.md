## Result
The player, the hollow and the knight each have a voice: grunts on enemy heavies and on the player's rolls and jumps, a cry on every hit that gets through, a death cry on the killing one. 33 recorded CC0 takes, on the Voice bus, tunable per event in F4 (`vox_…`).

## Decisions
### The player's attacks are silent
The first build grunted on heavies, criticals, guard counter and shield bash. Removed with its takes and event after the playtest. Undo cost: low (`vocal` on the actions, one row in the import table and one in `make_sfx.gd`). Source: Boyd, 2026-12-10.

### Takes picked by measurement, not by ear
I can't listen: I picked them from length, pitch, loudness and spectrograms. A take that sounds wrong is one word in the table of `tools/import_voices.sh`. Undo cost: low. Source: my call.

### The player's death cry is another speaker
The player's pack has no long take, so its death comes from the third voice of the knight's pack. Undo cost: low. Source: my call.

### Every roll grunts, quietly
The ticket asks for it (−15 dB). If it grates, lower `vox_player_effort` or clear `vocal` in `roll.tres`. Source: the ticket.

### The suite's per-scene time limit is 480 s (was 300)
The arena smoke runs in real time and now takes about 5 minutes. Source: my call.

## Left out
- Enemy light attacks and the training dummies are silent.
- No noticing / idle growls, no helmet muffling.

## Checked
- Smoke `_smoke_voices`: 11 moments: roll, hit, death, and each enemy's heavy, hit and death play their one vocal once; the player's heavy and charged heavy play none, nor does a block; every event has three takes or more.
- Not checked: how they sound. That needs your playtest.
