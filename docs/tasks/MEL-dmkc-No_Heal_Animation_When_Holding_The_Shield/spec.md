## Plan (sword hand chosen in chat, 2026-12-14)

- `StanceData.actions: Dictionary[StringName, ActionData]`: the stance's own version of an action, by id. The version keeps the id (flask count, heal effect, sound, the AI's heal punish all key on `heal`). `Player` resolves a press with `stance.actions.get(id, actions.get(id))`.
- `data/actions/variants/heal_sword_hand.tres`: `heal`'s timings, clip `mirror/Consume` (`Consume` added to `CharacterModel.MIRRORED`), `carry = 1`, `carry_wrist = (15, 90, -60)`. `variants/` is a subfolder so `ActionData.load_dir` doesn't load it under the same id.
- `ActionData.carry_wrist`: an action's own wrist bend in place of the weapon's `carry_wrist` (zero: the weapon's). `Player._update_carry` eases the bend between rotations while it shows and holds it while the weight fades, so leaving the heal doesn't pop.
- `sword_shield` and `sword_tower_shield` map `heal` to it; `sword` keeps `heal.tres` (left hand, `ual2/Consume`).
- Test: `loadout_test.test_shield_stances_drink_with_the_sword_hand`.
