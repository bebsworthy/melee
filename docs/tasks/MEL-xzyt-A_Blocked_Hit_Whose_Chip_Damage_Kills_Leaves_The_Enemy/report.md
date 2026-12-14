## Result
A blocked hit whose chip damage kills now plays the death behind the guard: the guard drops, any swing stops, then the death clip and the respawn run. The hit stays BLOCKED in the log, with the reaction "killed through the guard".

## Decisions
- **It dies on the block, not as a hit through the guard** (my call): the damage is still the chip, so the log shows the block as it happened.
- The death steps moved into `TrainingDummy._play_death(lying)`, shared by both paths.
- The player was already right: its `_damage` calls `_die`.

## Checked
- New gear smoke step `_smoke_block_kill`: the hollow is guarding at 1 HP and takes a blocked `heavy_a`; it must be dead and playing its death clip. Without the fix it fails ("dead true, reaction (none)"); with it, `block_kill=ual1/Death01`.
- The full suite: ALL CHECKS PASSED (170/170, 6 smoke scenes).
