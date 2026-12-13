# Melee prototype docs

- [Research report: Souls combat feel and engine choice](research/Souls%20combat%20feel%20and%20engine%20choice.md): the synthesis.
  - [Raw notes](research/notes/Souls%20combat%20feel%20and%20engine%20choice/): sourced detail on combat systems and frame data, movement/camera/hit feel, engine assessment, and the animation asset pipeline.
- [Research report: Souls combat next features](research/Souls%20combat%20next%20features.md): context attacks, charged heavy and guard counter, criticals, enemy AI, SFX/VFX, foot IK and look-at.
  - [Raw notes](research/notes/Souls%20combat%20next%20features/)
- [01 Minimum moveset and controls](design/01-minimum-moveset.md)
- [02 Engine decision](design/02-engine-decision.md)
- [03 Implementation plan](design/03-implementation-plan.md)
- [04 Asset notes](design/04-asset-notes.md): what was imported, rig facts, measured clip timings, crossfade spike
- [05 UAL Source clip catalog](design/05-ual-source-catalog.md): all 254 clips of the purchased Source editions, grouped by use, with what to use in each phase
- [06 M2 spec](design/06-m2-spec.md): rules, starting values, clips and tests for Phases 7–12
- [07 M3 spec](design/07-m3-spec.md): a runnable public build, loadouts and stances (shield on / off), the shield in combat, an elite knight (Phases 13–16)
- [08 Armor spec](design/08-armor-spec.md) (draft): mix-and-match armor in four slots for the player and enemies, body regions and part tags, rigid plates and skinned shells built in code, absorption / poise / equip load
- [09 Paladin spec](design/09-paladin-spec.md) (MEL-wzrk, built): gear any character can wear, weapon stats, the shields over plate arms, and a tower-shield enemy
- [10 Trial of Arms spec](design/10-trial-spec.md) (draft): the arena game: a six-round ladder in a Roman colosseum, Favor, the Grit / Wind / Might stats, loot and the armory
- Playtest logs: [docs/playtests/](playtests/). Playtest 1 (locomotion + camera): [2026-12-05-playtest-1.md](playtests/2026-12-05-playtest-1.md)

## Licence

The code and docs are MIT ([LICENSE](../LICENSE)). Third-party parts keep their own licences: the assets in `assets/` (CC0: Quaternius UAL and mannequin, Kenney sounds; see the `LICENSE.txt` / `CREDITS.md` files beside them) and `addons/gdUnit4` (MIT). Git-ignored assets in `assets/_private/` are not part of the repository and are not redistributable.
