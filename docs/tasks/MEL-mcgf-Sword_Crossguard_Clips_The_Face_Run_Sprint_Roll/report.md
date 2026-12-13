## Result
The sword no longer goes through the head. In run, sprint, roll and backstep the sword wrist bends so the blade lies back along the forearm: in the dive roll it no longer crosses the visor or sinks into the floor. Closest approach of the blade to the head's centre (the helmet is about 13 cm in radius):

| | before | after |
| --- | --- | --- |
| run | 13.7 cm | 37 cm |
| sprint | 12 cm | 33 cm |
| roll | 6 cm (and 35 cm into the floor) | 28–32 cm (9 cm above the floor) |
| backstep | 13.6 cm | 35 cm |

The longsword (paladin loadout, F8) uses the same grip and the same bend, and clears the same.

## Decisions
### A wrist bend, not a re-animated jog or a carry pose
The ticket's options were a softer jog arm swing (Blender), an IK reach limit, or a sword-carry pose layered over locomotion. The measurements showed the hilt was never the problem: the blade's angle was. One wrist bend fixes run, sprint, roll and backstep, keeps every clip as it is, and is data on the weapon, so each weapon can carry its own. Undo cost: low (`carry_wrist` zero). Source: my call.

### The angle came from a sweep
343 rotations, scored on clearance to the head, the torso, the left arm, the legs and the floor over a recorded roll, run and sprint. (−25, −60, 0) at full weight in the roll and backstep, half of it at run speed. Source: my call.

## Left out
- The roll's last tumble (about 0.6 s in): the blade comes within 3 cm of the right calf, as it did before.
- Enemies (the hollow's wake roll, their runs) don't use the bend yet. The modifier is on every `CharacterModel`, so it is one call for them.
- Lock-on strafing and the jump weren't changed: the jump keeps the run's bend for 0.1 s; strafing gets the run weight by speed.

## Checked
- Playtest 2026-12-13 (about 8 min, no errors in Godot's output): looks right, the user confirmed in chat.
- Arena measurement script (run, sprint, roll, backstep, jump) with and without the bend, for both swords. Renders of the roll from both sides (close-ups) and of the run.
- One batch of measurement runs printed per-frame script errors after `set_loadout` (`right_weapon` null in `CharacterModel` lines 234 and 281). Two reruns of the same cases were clean, and I couldn't reproduce it.
