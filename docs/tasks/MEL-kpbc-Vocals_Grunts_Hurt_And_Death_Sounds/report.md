## Result
The player, the hollow and the knight each have a voice: grunts on heavies (and the player's rolls, jumps and shield bash), a cry on every hit that gets through, a death cry on the killing one. 37 recorded CC0 takes, on the Voice bus, tunable per event in F4 (`vox_…`).

## Decisions
### Takes picked by measurement, not by ear
I can't listen: I picked them from length, pitch, loudness and spectrograms. A take that sounds wrong is one word in the table of `tools/import_voices.sh`. Undo cost: low. Source: my call.

### The player's death cry is another speaker
The player's pack has no long take, so its death comes from the third voice of the knight's pack. Undo cost: low. Source: my call.

### Every roll grunts, quietly
The ticket asks for it (−15 dB). If it grates, lower `vox_player_effort` or clear `vocal` in `roll.tres`. Source: the ticket.

### The suite's per-scene time limit is 480 s (was 300)
The arena smoke runs in real time and now takes about 5 minutes. Source: my call.

## Left out
- Light attacks and the training dummies are silent.
- No noticing / idle growls, no helmet muffling.

## Checked
- Smoke `_smoke_voices`: 11 moments (roll, heavy, charged heavy, hit, death; heavy, hit, death for each enemy) play their one vocal once; a block plays none; every event has three takes or more.
- Not checked: how they sound. That needs your playtest.
