# Trial of Arms spec: the arena game

Ticket: MEL-emhh. Scope: the first thing in the repo that is a game. The player fights a ladder of rounds in a Roman arena. Defeated enemies give **Favor**. Between rounds the player rests and spends Favor on three stats (**Grit**, **Wind**, **Might**), takes one piece of loot, and changes gear. Losing ends the run, and beating the last round (the paladin) wins it. There is no save: every run starts from nothing.

Every value is a **starting value**: it goes in `data/` and is tuned live in F4. Each phase ends with a playtest. **Status:** phase A (the colosseum and the trial scene) built 2026-12-16, awaiting its playtest; B to D not built.

## 0. Ground rules

- **The combat is done; this is a frame around it.** The trial adds no new moves, enemies or AI behaviours. Enemies are the hollow, the knight and the paladin with their existing data, plus loadout overrides. Any gear fits any actor, so an "armored hollow" is a hollow scene with another loadout, not new code.
- **`arena.tscn` stays the test bench.** The trial is its own scene and script. The arena and its smoke run don't change, and every new player hook defaults to today's behaviour (no stats = today's numbers).
- **Pure rules, unit-tested.** Stat curves, level costs, loot offers and the run's bookkeeping are `RefCounted` classes with no nodes (`StatRules`, `LootRules`, `TrialRun`), like `ArmorRules` and `HollowRules`.
- **Everything is built in code or from assets already in the repo.** The colosseum is generated (`tools/blender/arena/`, put together by `tools/make_colosseum.gd`), so it is redistributable.

## 1. Names (decided by recommendation, cheap to change)

| Thing | Name | Why |
|---|---|---|
| The mode | **Trial of Arms** (code: `trial`) | |
| Currency | **Favor** | It is the crowd's favor, earned in front of them, and it fits the Roman arena. "Essence" is generic fantasy and says nothing about where you are. Reads well in callouts: "+300 Favor". |
| Health stat | **Grit** | One short word, the same register as the other two. "Constitution" is long for a UI row. |
| Stamina stat | **Wind** | A stat called "Stamina" would be confused with the stamina bar it raises. Wind ("second wind", "out of wind") is the breath you fight and roll on. |
| Damage stat | **Might** | Reads cleaner than Brawn. |

The names are display strings in `data/tuning/stat_tuning.tres` and in `TrialData`: renaming is a data edit.

## 2. What is in the way today

| Today | Where | Effect |
|---|---|---|
| The player respawns at the start after `respawn_time` | `Player._process` / `respawn()` | death can't end a run |
| Enemies get up refilled after death (`respawn_time`) | `TrainingDummy` | a defeated enemy comes back |
| There is no death signal on enemies | `TrainingDummy` | nothing can count kills |
| Enemies leash back to where they were placed | `HollowAI` (`leash_fight` 25 m, `leash_always` 40 m) | spawned at a gate, they would walk back to it |
| Max HP and stamina are read straight from `PlayerTuning` (`player.gd`, `stamina.gd`, `hud.gd`) | | stats can't raise them |
| Equip capacity is `ArmorTuning.equip_load_max` for everyone | `ArmorRules.stats` | Wind can't raise it |
| Weapons have `damage_scale` but nothing scales with a stat | `HitEvent.from_attack` | Might has nowhere to go |
| The player's starting loadout is the full knight set | `data/loadouts/player.tres` | nothing left to find as loot |
| Weapons carry no weight | `WeaponData` | the load only counts armor (it is kept that way here; see §11) |
| No title, pause or end screens; F-keys and the tuning panel are always live | `arena.gd` | |

## 3. The run

```
Title ──Start──▶ Round 1 ─win─▶ Rest ─Next─▶ Round 2 ─▶ … ─▶ Round N (boss) ─win─▶ Victory
                    │                                            │
                    └──────────────── die ───────────────────────┴──▶ Defeat
Victory / Defeat ──▶ Results (time, rounds, kills, Favor earned, parries, ripostes, damage taken) ──▶ Title
```

- **Round start.** The player stands at the west gate (the Gate of Life). A banner reads "Round 2: The Twins" for 2 s. The east gate (the Gate of Death) rises, the round's enemies walk out from the tunnel behind it, and the gate drops behind them. Enemies are aggressive at once: they start in BATTLE with the player as their target, never IDLE.
- **During the round** the HUD shows the player's HP, stamina, flasks and Favor. A boss round adds a boss bar along the bottom (name, HP, and a stance pip row).
- **An enemy dies:** its ragdoll and death play as today, it gives its Favor ("+100 Favor" callout at the kill, the HUD counter ticks up), then it stays down. It doesn't get up, and its body is removed 6 s later or at round end.
- **Round won** when every enemy of the round is dead: a "Victory" sting, then 2 s later the rest opens. Your HP, flasks and stamina are refilled at the rest, not before.
- **Death:** "YOU DIED" as today, no respawn. After the ragdoll settles (3 s), Defeat → Results. All Favor, levels and loot are gone.
- **Pause** (Esc / Start): Resume, Abandon run (→ Results), Quit. The tuning panel (F4) and F1/F7 debug overlays stay available in the trial; F-key cheats are debug-only (§9).

### The ladder (starting list, in `data/trial/trial_of_arms.tres`)

| # | Name | Enemies | Favor | Teaches |
|---|---|---|---|---|
| 1 | The Rabble | hollow | 100 | the basics |
| 2 | The Twins | hollow ×2 | 200 | two at once (one melee token: they take turns) |
| 3 | The Sworn Knight | knight | 300 | guard drops, parries, delayed overheads |
| 4 | Iron and Rags | hollow, armored hollow (knight armor) | 250 | armor absorbs; heavies and Might matter |
| 5 | The Knight's Retinue | knight, hollow | 400 | a dangerous one and a nuisance |
| 6 | **The Paladin** (boss) | paladin | 1000 | everything; the boss bar |

Favor available before the boss: 1250, plus bonuses (§4). That buys about six levels (§5) by the boss, so the run's progress is noticeable but not decisive.

## 4. Favor

- **`TrainingDummy.favor`** (export, int): what the enemy gives on death. Hollow 100, armored hollow 150 (set by the round entry, §8), knight 300, paladin 1000. Training dummies give 0.
- **Bonuses** (crowd-pleasers, in `TrialData`):
  - **Flawless**: the round won without taking HP damage: +25% of the round's Favor.
  - **Finisher**: an enemy killed by a riposte, backstab or guard counter: +20% of its Favor.
  
  Each bonus has its own callout. The bonuses come from events that already exist (`HitEvent` from `hit_landed` / `hit_taken`, the crit ids in `Player.CRITS`).
- **The HUD** shows Favor under the flasks, with a short count-up when it changes.
- **Spending** only happens at the rest (§6). Leftover Favor carries to the next rest within the run.

## 5. Stats: Grit, Wind, Might

Each stat has a level from 1 (start) to 10 (`max_level`). What a level adds comes from a **gain table per stat** in `data/tuning/stat_tuning.tres` (`PackedFloat32Array`, one entry per level after the first). The tables carry the soft caps: early levels give more.

| Stat | Raises | Gain per level (levels 2 → 10) | At level 7 (6 bought) |
|---|---|---|---|
| **Grit** | max HP (base `PlayerTuning.hp_max` 100) | 12, 12, 12, 10, 10, 8, 6, 5, 4 | 164 HP |
| **Wind** | max stamina (base 100) | 8, 8, 8, 7, 6, 5, 4, 3, 3 | 142 |
| | and equip capacity (base `ArmorTuning.equip_load_max` 60) | 6, 6, 6, 5, 5, 4, 3, 3, 2 | 92: the knight set (38) drops from 63% to 41% load (still medium; light, under 30%, needs 127) |
| **Might** | damage of the right-hand weapon's attacks: × (1 + bonus × `WeaponData.might_scaling`) | +5%, 5, 5, 4, 4, 3, 3, 2, 2 | +26% |

- **Level cost** rises with the total levels bought across all three stats (as in the Souls games), so spreading points and specializing cost the same: `cost(n) = round(cost_base × cost_growth^n)`, n = levels bought so far in the run. Starting values: base 100, growth 1.2 → 100, 120, 144, 173, 207, 249, 299 … (six levels = 993 Favor).
- **`WeaponData.might_scaling`** (new, default 1.0): the arming sword 1.0, the longsword 1.15. The other weapons stay at 1.0 until their own pass (MEL-kspe). Shield strikes (`strike_shield`) don't scale, as with the weapon's other stats.
- **Might multiplies damage only**, not stance or block stamina: it makes you kill faster without changing how stance breaks feel. Revisit after the playtest.
- **Bars grow with max**, as in the Souls games: the HP and stamina bars' widths scale with the max (capped at 1.6× today's width), so a level-up is visible in the HUD.

### Code

- **`StatTuning`** (`scripts/tuning/stat_tuning.gd`, `data/tuning/stat_tuning.tres`): names, gain tables, `max_level`, `cost_base`, `cost_growth`. It is added to the F4 panel in the trial.
- **`StatLevels`** (`Resource`): `grit`, `wind`, `might` (ints, 1 = base). The player's `stats` export, null = base. The arena and every test leave it null.
- **`StatRules`** (pure): `bonus(stat, level, t)`, `cost(levels_bought, t)`, `can_raise(levels, stat, favor, t)`.
- **Player hooks**, each defaulting to today's number when `stats` is null:
  - `Player.hp_max()` and `Player.stamina_max()`: every read of `tuning.hp_max` / `tuning.stamina_max` in `player.gd` and `hud.gd` goes through them; `Stamina.configure` takes the max as an argument. (The arena smoke keeps reading `tuning.hp_max`: with no stats it is the same number.)
  - `Equipment.capacity` (0 = the tuning's): `ArmorRules.stats(pieces, t, capacity)`.
  - `Player.damage_scale()`: the two `HitEvent.from_attack` calls in `player.gd` multiply `ev.damage` by it.
  - `Player.set_stats(levels)` applies all of it and keeps the current HP *fraction*, so a level-up at the rest (where HP is full anyway) doesn't change how hurt you look.

## 6. The rest

The rest is a full-screen panel over the paused arena: the player stands in the Gate of Life, and the camera frames them from the front. The panel is a Godot `Control` that works with mouse, keyboard and pad (focus neighbours set; A / Enter confirms, B / Esc backs out). Three tabs (LB / RB or Q / E switch them):

1. **Level up.** The three stats with their current level, what the next level gives ("Grit 4 → 5: max HP 136 → 146"), and its cost. You queue levels with +/-, see the total cost and the new numbers, then confirm. Unaffordable rows are greyed out with the Favor still needed.
2. **Spoils.** Up to three offers: pick one (§7). Rest is the only time to pick; an unpicked rest forfeits the spoils.
3. **Armory.** What you own (§7) by slot: right hand (up to 2 slots), left hand (up to 2 slots: a shield or empty), and the four armor slots. A summary column previews HP, stamina, absorb, poise, load (% and tier, red when overloaded: no roll) and the light attack's damage. Confirm applies it with `Player.set_loadout`.

**Next round** (Start / Space) closes the rest. It asks to confirm if Favor could still buy a level or the spoils are unpicked. HP, flasks and stamina refill when the rest opens.

## 7. Loot and the armory

- **The player starts as a gladiator:** a new loadout `data/loadouts/gladiator.tres`: arming sword, no shield, no armor. This is what the armory starts with. Everything else is found.
- **Offers after a round** = (every item in the defeated enemies' loadouts ∪ the round's `spoils` list) − what you already own. They are drawn without repeats with the run's seed, up to `offers` (3). Items are weapons, shields and armor pieces. `LootRules.offers(pool, owned, rng, count)` is pure and unit-tested.
- **A flask charm** (+1 flask for the rest of the run, max +3) is always added to the pool, so there is always something to take.
- **When the pool is empty** (all owned), one offer is a **purse**: Favor equal to 30% of the round's.
- **Starting spoils** per round (in the ladder data): round 1: heater shield; round 3: knight helm and arms; round 4: knight chest and legs (also worn by the armored hollow); round 5: longsword. The paladin's set and the tower shield are the boss's, so they are only seen at the end (they would matter in a later run with an "endless" or New Game+ mode, §11).
- **Owned items** are a `TrialRun.armory` list of resources (WeaponData / ArmorData). Building a loadout from it is `TrialRun.loadout()` → a new `Loadout`. Armor pieces go into `Loadout.armor` keyed by slot, as `Equipment` already does.
- **The undersuit** of a set comes free with its first piece (it is the cloth under the plate, `hides_body`).

## 8. The colosseum (built)

A single arena that reads as Roman at a glance: an ageing amphitheatre late in the afternoon, its crown broken down in the south-west where the sun comes through. The architecture, props and textures are generated in Blender (`tools/blender/arena/`, `just arena-assets`; notes in `04-asset-notes.md`). `tools/make_colosseum.gd` (`just colosseum`) puts them together with the collision, gates, fires, sun, sky and air into `scenes/trial/colosseum.tscn`: edit the tool, not the scene. The trial scene instances it. (The first plan was one GDScript generator on `mesh_kit`; Blender was the better tool for this much detail.)

![From the Gate of Life, the game's camera](img/trial_play.jpg)
![The emperor's box](img/trial_box.jpg)
![From the crown](img/trial_top.jpg)

| Part | Size | Notes |
|---|---|---|
| Sand floor | ellipse 36 × 26 m | flat collision; larger than the lock range (15 m) but small enough that a fight never loses the walls. The shader (`sand.gdshader`) lays trampled sand, old stains and, where the sand has been cleared, the paving: flags along the wall and a 6 m emblem (laurel and sword) in the middle, read from the Gate of Life. |
| Podium wall | 4.0 m, railing to 5 m | 22 bays between pilasters: red painted panels with bronze shields and spears, barred cells, hanging banners; a Greek-key frieze, dentils, a bronze lattice railing with braziers. Collision: boxes on the ellipse's chords, 9 m tall (the camera never gets over it). |
| Gate of Life (west) / Gate of Death (east) | 3.5 m wide arches, a 6.6 m brick tunnel behind each | flat gatehouses with two free marble columns, a gable and two statues, inscribed PORTA TRIVMPHALIS and PORTA LIBITINENSIS. `Portcullis` (`open()` / `close()`, `moved`): up in 1.8 s, dropped in 0.7 s, with chain and slam sounds. Enemies wait at `Colosseum.enemy_start()` in the east tunnel. |
| Lower seats | 4 rows, to 5.8 m | with stairways; no collision (nothing gets past the wall). |
| Gallery | arcade, 5.8 to 10.4 m | 36 arches over a dark brick corridor, some with statues or firelight. It is what the default camera sees above the wall. |
| Upper seats and crown | to 18 m | the crown is an arcade of separate blocks, open to the sky, broken down in the south-west and north-east, its rubble on the seats. |
| Emperor's box | north side | a marble temple front over the sand: FAVOR POPVLI ("the people's favor"), purple hangings, a throne, standards, eagles. |
| Velarium | south-east | nine red and ochre strips on masts, moving in the wind, one torn. |

- **Light:** a low warm sun from the south-west (33° up) puts about half of the sand in the sun, the rest in the crown's shadow; volumetric haze, braziers and torches (`ArenaFire`), dust and blown sand. No baked light or GI: occlusion is in the vertex colours, and the stone shader adds the sand's bounce. SDFGI was tried and added nothing visible.
- **Cost:** measured on the M6 with one hollow standing by: 6 to 8 ms a frame at 1600 × 900, 10 to 12 ms in a 3024 × 1700 window, the sun's shadows the largest part. `Colosseum` caps the 3D view at 2.4 million pixels (`MAX_PIXELS`) and upscales beyond that.
- **Sound:** the gates only: the winch as one rises, the slam when it lands. Here they are Woosh takes in `assets/_private/` (`tools/woosh/prompts_gates.json`); a public clone falls back to Kenney recordings. The crowd bed, its swells and a fire crackle are still open (the one optional part).
- **Checks:** `trial.tscn -- --smoke` (in `SMOKE_SCENES`): the wall stops a body all the way round, the camera stays inside it, the navmesh covers the sand and the tunnel, the gates stop a body only when down, and a hollow walks out of the tunnel to the player. `just trial-shots <dir>` saves pictures from set places.
- **No crowd figures** in this pass (§11).

## 9. Scene, code and debug

- **`scenes/trial/trial.tscn`** + **`scripts/trial/trial.gd`**: the colosseum, the player (`stats`, `loadout` = gladiator, `auto_respawn` off), the camera rig, HUD, Sfx/Vfx, HitFeedback, overlays, tuning panel and the trial's UI. `trial.gd` spawns enemies, watches deaths, runs the flow (§3) and owns a `TrialRun`.
- **`TrialData`** (`scripts/trial/trial_data.gd`): `rounds: Array[RoundData]`, bonuses, `offers`, the starting loadout. **`RoundData`**: `title`, `enemies: Array[RoundEnemy]`, `spoils`, `boss`. **`RoundEnemy`**: the scene (hollow / knight / paladin), an optional `loadout` override, an optional `favor` override, an optional `name` for the boss bar.
- **`TrialRun`** (pure): seed, round index, Favor (earned / spent), `StatLevels`, levels bought, the armory, flask charms, run stats for the results. Unit-tested.
- **New hooks on existing code** (each defaulting to today's behaviour):
  - `Player.auto_respawn := true` (the trial sets it false).
  - `TrainingDummy.favor`, `TrainingDummy.stays_dead := false`, and a `defeated(by)` signal emitted once when HP reaches 0.
  - `Hollow.home` settable after spawn (the trial sets it to the arena centre, with leashes larger than the arena), and a `Hollow.engage(target)` that starts it in BATTLE.
  - The player hooks of §5.
- **The project's main scene** stays the arena (decided, §12): `just trial` runs the trial, `just play` the test bench.
- **Debug** (only with `--debug-trial` or in a debug build): F9 gives +500 Favor, F10 kills the round's enemies, `-- --round=N` starts at round N with the Favor and levels you would have had (a level spread from `TrialData.debug_levels`), `-- --seed=N` fixes the loot.
- **F1** adds a trial line: round, enemies left, Favor, levels, the seed.

## 10. Phases

### Phase A: The colosseum and the trial scene
**Built 2026-12-16.** `tools/make_colosseum.gd`, `colosseum.tscn`, `trial.tscn` with the player, camera, HUD and a single hollow placed by hand. Light, materials, gates that open and close (G in debug).
**Done when:** you can run, roll and fight a hollow there at 60 fps; the camera never clips into the stands; the navmesh covers the floor and tunnel. **Playtest:** does it read as a Roman arena? Is the floor the right size for one and for two enemies?

### Phase B: The ladder, Favor and the flow
`TrialData` / `RoundData` / `TrialRun`, the spawner, `defeated` / `stays_dead` / `auto_respawn` / `engage` / `home`, round banners, the boss bar, Favor and bonuses on the HUD, the title, pause, victory, defeat and results screens. The rest is a placeholder "Next round" button.
**Done when:** a full run can be won and lost (with F10 for speed), Favor adds up as the table says, and the smoke covers both. **Playtest:** is the ladder's difficulty curve right *without* stats? (It should be hard: stats are the help.)

### Phase C: Grit, Wind, Might
`StatTuning` / `StatLevels` / `StatRules`, the player hooks, `WeaponData.might_scaling`, the bars that grow, the rest's Level-up tab.
**Done when:** a level of each changes the number the table says (unit tests and the smoke), and the arena smoke is unchanged. **Playtest:** does each stat feel worth buying? Does six levels by the boss feel like progress?

### Phase D: Loot and the armory
The gladiator loadout, `LootRules`, the flask charm and the purse, the Spoils and Armory tabs, the round spoils.
**Done when:** a seeded run offers the same spoils, picks land in the armory and can be worn, and an overloaded armory choice warns before you leave the rest. **Playtest:** a full run, start to win: does the run have a shape (bare gladiator → armored, shielded fighter)? Which picks are never taken?

Each phase updates the frame-data sheet only if `data/actions` or the tuning change (Might isn't in the sheet: it is per run, the sheet stays at level 1).

## 11. Later (not in this ticket)

- **Saving**, meta-progression across runs (unlocks, a starting-gear choice).
- **Crowd figures** in the stands (billboards or low-poly instanced mannequins) and crowd reactions to style (a parry, a riposte).
- **Endless / New Game+** rounds with enemies that scale, and more rounds to use the paladin's gear.
- **Weapon weight** in the equip load, and the arsenal (MEL-ssgd, MEL-kspe) in the loot pool once each weapon has its own pass.
- **Shops** (spend Favor on items as well as levels), a fourth stat (Dexterity-style scaling) once there are weapons that want it.
- **Arena hazards** (spike traps, a lion gate) and arena variants.

## 12. Decisions (yours; defaults in bold)

1. **Names:** **Favor; Grit / Wind / Might** (§1).
2. **Death:** **ends the run** (all lost). Decided 2026-12-14.
3. **Where the rest happens:** **a panel over the arena at the Gate of Life**, or a cell under the arena (a second small scene).
4. **Main scene:** **the arena stays main** until the trial has passed its playtests. Decided 2026-12-14.
5. **Starting gear:** **gladiator (sword only, no armor)**, or a choice of three starting kits (a later step).
6. **Might scales damage only** (**yes**), or stance damage too.
