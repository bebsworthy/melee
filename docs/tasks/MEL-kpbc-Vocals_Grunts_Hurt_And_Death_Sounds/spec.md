## Rules
- Events `vox_<voice>_<kind>` in the sound library, on the Voice bus: `effort` (player only), `heavy` (enemies only), `hurt`, `death`, for `player`, `hollow`, `knight`. The training dummies stay silent (`voice` empty).
- Grunts: `ActionData.vocal`. Effort: the player's roll and jump. Heavy: the enemies' heavies, the hollow's lunge, the knight's riposte. All the player's attacks are silent (Boyd, playtest 2026-12-10), and so are enemy lights.
- Timing: an attack's grunt peaks at its hitbox (a critical's at `effect_at`), never during a held charge; anything else's starts with the action.
- Hurt on hits that get through (HIT, GUARD_BREAK, criticals, shrugged-off hits too); silent on blocks and deflects. The killing hit plays the death cry instead.
- One vocal at a time per character: a new one cuts the last.

## Takes
CC0 recordings from opengameart.org (download approved by Boyd, 2026-12-10), one speaker per character: "15 vocal male strain/hurt/pain/jump sounds" (player), "Male Grunt/Yelling sounds" (knight; the player's death), "Zombies Sound Pack" (hollow). `tools/import_voices.sh` pitches, trims, fades and normalizes the takes listed in its table into `assets/audio/voice/`; `tools/make_sfx.gd -- --library` picks them up by name.

## Code
`ActorFx` (`_grunt`, `_on_hit_taken`, `vocal`, counter `vocals`), `voice` on `Player` / `TrainingDummy`.

## Tests
Smoke `_smoke_voices`: every event has three takes or more on the Voice bus; roll, enemy heavy, hit and death each play their one vocal once; a block and the player's heavies play none.
