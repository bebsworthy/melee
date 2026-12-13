## Plan

- **Spin on the blow:** a knockdown turns the enemy toward the player during the first `fall_turn_time` s of the fall, at `fall_turn` deg/s, pivoting on the pelvis (`Hollow._reacting` → `_pivot_turn`). Its fall then goes away from the player, and it lands on its back facing them.
- **No turn lying down:** the get-up turn (`wake_turn`) waits until the pelvis is `wake_turn_height` m above the ground (`Hollow._pelvis_height`, the animated pose). This covers the turn left over when the player walks round it, and the backstab fall, which plays its own clip.
- Fields in `HollowAIData` "Getting up", on for all three enemies (900°/s, 0.25 s, 0.5 m).
- Check: `_smoke_getups` step 3 (`_watch_getup`): floored from behind, at most 30° off the player as the get-up starts, at most 5° turned while low, the pelvis not closer to the player than before.
