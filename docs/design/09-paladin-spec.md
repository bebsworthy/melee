# Paladin spec: shared gear, weapon stats, and a tower-shield enemy

Ticket: MEL-wzrk. Scope: a new enemy in the paladin armor with the tower shield and the longsword, built so that the player can wear the same gear. Most of the work is the shared gear; the enemy itself is then a scene and data files. The models all exist (`assets/armor/paladin_*`, `assets/weapons/longsword.glb`, `tower_shield.glb`): nothing new is modeled, except longer fittings behind the two shields (§4).

Every value is a **starting value**: it goes in `data/` and is tuned live in F4. Each phase ends with a playtest. **Status:** all four phases are built (A to C 2026-12-10, D 2026-12-11).

## 0. Ground rules

- **An enemy is gear plus a brain.** Gear (`Loadout`: weapons, shield, armor) gives the look, damage, reach, guard numbers, absorption and poise. The brain (`HollowAIData`) gives the behaviour. Neither knows about the other.
- **One loadout file, anyone can wear it.** `data/loadouts/paladin.tres` is worn by the paladin and, with a debug key, by the player. That is the test that the gear is really shared.
- **No paladin code.** A new behaviour is a field on `HollowAIData` that any enemy can turn on. There is no `paladin.gd`, and `knight.gd` goes away.
- **The current balance holds.** The arming sword is ×1 in everything, and the hollow and the knight keep their numbers.

## 1. What is in the way today

| Today | Where | Effect |
|---|---|---|
| Only the player has a `Loadout` | `Player._equip_loadout`, `set_armor` | enemies can't wear armor; their weapons are set on the model in the scene |
| The enemy tint is a `material_override` on every mesh | `TrainingDummy._ready` | it would paint the gold armor grey |
| Weapons have no stats | `WeaponData` | the longsword is the arming sword with 16 cm more reach (the sweep reads its tip) |
| Enemies use a fixed striking distance | `Hollow.strike_spacing` | with a longer sword they stand too close |
| A shield's block numbers apply only to the knight | `Knight._guard_absorb`, `_guard_cost_scale`, `_block` | any other enemy with a shield blocks like a sword |
| The bash's hit line is the heater's outline | `CharacterModel.SHIELD_LINE` | the taller tower shield would miss with its top and bottom |
| Enemy swings always sweep the sword | `TrainingDummy._update_sweep` | an enemy can't bash with its shield |
| The player ignores `ActionData.stagger` | `Player.take_hit` | armor poise would shrug an enemy's bash off |
| The plate arms go through the shield | §4 | visible on the player now |

## 2. Shared gear (phase A)

- **`Equipment`** (`scripts/combat/equipment.gd`, `RefCounted`): holds a character's model, its own copy of the loadout, and the armor's `ArmorRules.Stats`. It puts on the weapons, worn items and armor, and changes them (`apply()`, `set_armor()`, `set_loadout()`). The player's code moves into it; `Player.set_armor` stays as a thin call.
- **`TrainingDummy.loadout`** (export). The scenes of the hollow, the knight and the dummies name a loadout instead of setting weapons on the model: `data/loadouts/{dummy,hollow,knight,paladin}.tres`. `CharacterModel.right_weapon` / `left_weapon` stay as what is held now.
- **Order at start:** gear first, then the stance and its animation layers, which depend on what is held.
- **Armor on enemies:** every place an enemy loses HP (hit, shrugged-off hit, chip through a block, critical) goes through one `_damage()` that takes the absorption off after the guard, as on the player. Flinch poise = the enemy's own `poise_max` + the armor's poise.
- **Equip load** does nothing for enemies: they have no stamina or rolls. Their speed comes from their body tuning.
- **Tint:** `body_color` becomes an export and paints only the mannequin, never worn pieces.
- **Shield rules move from `Knight` to `Hollow`**, and apply when the guard in use is a shield's (`GuardData.is_shield`): its absorb, its stability, and the blocked hit's stance damage. With a sword only, the hollow blocks as now.
- **The parry moves too**; it is already off unless `parry_hits` > 0. `knight.gd` is then empty and is deleted; `knight.tscn` runs `hollow.gd`.
- **The bash's hit line** becomes `WeaponData.strike_line` (points on the shield's face). The heater keeps today's five points; the tower shield gets its own for 0.55 × 1.07 m.
- **F8 cycles the player's gear:** `player` (the knight set) → `paladin` → bare. It works only while standing or moving. F1 shows the loadout's name. F8 was already planned for this in the [armor spec](08-armor-spec.md) §5.

**Done when:** the suite passes with unchanged numbers for the hollow and the knight, and F8 puts the player in the full paladin gear: idle, run, roll, guard, bash, ragdoll.

## 3. Weapon stats (phase B)

New fields on `WeaponData`, all 1.0 by default, which scale whatever attack is made with that weapon:

| Field | Scales | Arming sword | Longsword |
|---|---|---|---|
| `damage_scale` | `ActionData.damage`, criticals too | 1.0 | 1.15 |
| `impact_scale` | `stance_damage`, and the `block_stamina` a blocked hit costs | 1.0 | 1.25 |
| `stamina_scale` | the attack's `stamina_cost` (the player's only) | 1.0 | 1.15 |

- **Reach is measured, not typed:** the distance from the weapon's grip to its tip, less the arming sword's 0.873 m. It is added to the player's `lock_attack_spacing`, the enemies' `strike_spacing`, and the act table's sword `reach`. The longsword gives +0.157 m. The backswing and hit sweep already follow the model.
- **One place to compute a hit:** `HitEvent.from_attack(attacker, action, weapon)` fills damage, stance and a new `HitEvent.block_stamina`. The player, the enemies and both critical paths use it, and receivers read the event instead of `ev.action`.
- **Shield strikes** (`strike_shield`) ignore the sword's scales.
- **The trade:** the longsword hits harder and further for the same damage per stamina, so a full bar buys fewer swings (light: 5.8 instead of 6.7). Its attack speed is unchanged.
- **The other ten weapons** stay at ×1 until each gets its own pass (MEL-kspe). Their reach works at once.
- **The frame-data sheet** gets a weapon table, and shows enemy swings with the weapon each enemy holds.

**Done when:** the sheet is identical for the arming sword, and a unit test checks a longsword hit's damage, stance, stamina and block cost.

## 4. The shield over plate arms (phase C)

Measured 2026-12-10 in the guard pose with `--shield-clash` (how far the arm reaches past the board's back):

| Arm | Shield | Depth |
|---|---|---|
| Bare, or undersuit only | tower | 0 mm |
| Paladin arms | tower | 62 mm |
| Knight arms | heater | 74 mm |

The boards are about 15 mm thick, so the plates come out through the front. The player has this today.

- **First find which plates** go through: the forearm plate all along, or only the elbow's wing.
- **Then move the board away from the arm** by lengthening the grip bar's and strap's brackets behind both shields, and refit them (`--shield-grip --clear=`). The fist stays on the bar, and the armor isn't touched. Both shields are generated by our scripts (`tools/make_shield.gd`, `tools/blender/weapons/`).
- **If only the elbow wing is at fault**, shortening the left one is the smaller change, but it edits the armor model: ask first.
- **The tower shield rides sideways** outside the guard (seen in phase A's renders): it is strapped to the forearm, and the idle and run arm pose holds that level. Guarding, it stands upright. A fix needs an arm pose per shield, since the stance has one for all shields.
- `--shield-clash` gets a `--armor` column in the asset notes, and stops assuming the heater's board thickness.

**Built (2026-12-10):** only the elbow plate was far out (the rest of the arm stands about 2 cm past the board), so the boards are 5 cm further from the arm at the strap and turned 9.5°, their elbow end further out, instead of 7 cm further all along. Both armors with both shields: 0 mm in everything but the bash, where the upper arm touches the board's corner for 0.1 s (6–14 mm, short of the face). The tower shield has its own stance and a built carry pose that stands it upright at the front left; it leans with the body in a sprint. The grip bars moved into the fist. Not done: a shield **on the back** goes 3 cm into a cloak, more into the knight's collar.

**Done when:** at most 5 mm in idle, guard, walk, sprint, roll and bash for both armors with both shields, and renders look right with a bare arm too (the gap is wider there).

## 5. The paladin (phase D)

**The idea: a wall.** The knight is a duelist that punishes mashing with a parry. The paladin punishes standing in front of it: it walks you down behind the tower shield, breaks a held guard, and answers hits on its shield with a counter. It is slow to turn and has no lunge, so moving beats it.

### Body

| | Hollow | Knight | Paladin | From |
|---|---|---|---|---|
| HP | 200 | 300 | 240 | scene |
| Absorb | 0% | 0% | 40% | armor |
| HP ÷ what gets through | 200 | 300 | 400 | |
| Flinch poise | 20 | 30 | 40 (own 0 + 40) | armor |
| Stance | 50 | 80 | 110 | scene |
| Guard stamina | 40 | 70 | 80 | scene |
| Shield stability | – | 45% | 62% | shield |
| Walk / run (m/s) | 1.5 / 4.0 | 1.5 / 4.0 | 1.3 / 3.2 | `paladin_body.tres` |
| Turn rate while walking | no limit | no limit | 110°/s | new `turn_rate_max` |
| Turn rate in a swing's free window | 450°/s | 450°/s | 240°/s | `fast_turn` |

What that means with the arming sword:

- **To kill:** 34 lights or 12 heavies that get past the shield (knight: 25 and 9). A riposte takes 57, 24% of its HP.
- **To flinch it:** 4 lights or 2 heavies in a row.
- **To break its stance through the shield:** 4 hits of 30 stance (charged heavy, jump heavy, guard counter), or 8 bashes.
- **To run its guard out:** about 12 lights, 4 heavies or 5 bashes, less its small regen.
- **To get behind it:** at 2 m, circling locked on is about 96°/s, so it keeps up. Sprinting round at 2.5 m is about 160°/s, and a roll past its side is faster still. Its back is open to a backstab.

### What it does

| Act | Swings | Close / mid / far | Cooldown | Reach | Why |
|---|---|---|---|---|---|
| `string` | `hollow_light`, `hollow_light_b`: 1 (60%) or 2 (40%) | 35 / 10 / 0 | 1.5 s | 1.9 m | its basic pressure |
| `overhead` | `hollow_heavy`, 25% `knight_heavy_delay` | 20 / 30 / 0 | 4 s | 2.6 m | its big hit: 34 damage, 21 in plate |
| `bash` | `paladin_bash` | 25 / 0 / 0 | 4 s | 1.4 m | breaks a held guard |
| `press` (strafe) | circles at 1.8–2.4 m, guard up | 15 / 40 / 0 | – | – | stays in your face; the knight circles at 3–4 m |
| `approach` | walks in, guard up; runs beyond 12 m | 0 / 0 / 100 | – | – | |

Reach is before the longsword's +0.16 m.

- **Guard:** held while walking and circling (`guard_moving`), and through each swing's wind-up until the hitbox opens (`guard_windup`, 2026-12-13; it used to drop 0.5 s before each first swing, see "The shield bash" below). There is no opening from the front before its hit.
- **Bash (`paladin_bash`):** `ual2/Shield_Dash` with the wind-up held, since the player's 0.08 s start can't be read.
  - It starts in at least 0.40 s and has at least 0.7 s of recovery.
  - 10 damage, `block_stamina` 62 with `guard_pressure` 2: a full bar behind the heater shield takes one, and the second breaks it. (At the 50 first planned, what the guard regains between two bashes was enough to hold the second.)
  - It staggers you through armor poise if you aren't guarding. `Player.take_hit` learns to honour `stagger`.
  - Holding your guard longer than 1 s makes it 3× as likely (`turtle_act`, `turtle_mult`).
- **Guard counter (new, any enemy):** after it blocks `counter_hits` (2) hits at most `counter_gap` (0.9 s) apart, it answers `counter_chance` (70%) of the time with `paladin_counter`.
  - `ual2/Sword_Heavy_B` slowed, 26 damage before the longsword, first active frame at least 0.55 s after the block.
  - After two lights you can still roll in time if you stop there; a third light gets you hit.
  - The rule is `HollowRules.guard_counter`, pure and unit tested like `parry`.
  - It keeps the shield up for `counter_gap` after a block before it drops it to swing, or a second light mostly met a lowered guard.
- **Back-check (new, any enemy; 2026-12-12):** the playtest beat it with 12 backstabs, five in a row on one life, by circling: it turns at 110°/s and only swings once it faces you, so behind it nothing came. Now, after `flank_time` (0.5 s) with you at least `flank_angle` (100°) off its front and within `flank_range` (2.5 m), it steps round toward you and cuts (`paladin_back_check_l` / `_r`, by the side you are on).
  - `pose/back_check_l` / `_r`: the steps of `Turn180_L` / `_R` with the clip's own turn taken out, then `Sword_Heavy_C` (spliced by `tools/make_poses.gd`). The action turns the body at 360°/s until 0.6 s, so the feet step through the turn.
  - Active 0.77–0.93 s, 24 damage before the longsword (28 with it), hyperarmor from 0.2 s. Its roll catch holds it if you roll early in the turn: roll on the cut.
  - Standing still behind it doesn't bring it (it turns out of the zone first); circling does. One flank still opens a backstab; staying on its back gets you cut.
  - The rule is `HollowRules.flanked`; the AI starts it in `HollowAI._back_check`.
  - From 60° off (2026-12-13, the side check below): `flank_angle` 60, `flank_time` 0.4 s.
- **Aim (new, any enemy; 2026-12-13):** the next playtest strafed round it close, locked on. At 1.3 m that circles it at about 150°/s: faster than it turns walking (110°/s) or tracks a swing (100°/s, 60°/s on a string's second hit). Its swings went straight past, then it stood in the recovery while the player walked to its back. Now (`HollowAIData` "Aim", off for the hollow and the knight):
  - **It aims ahead** (`lead` 1): the wind-up turns to where you will be at the hit (your velocity × the time left, at most `lead_max` 0.5 s). A swing starts once its tracking can turn there, not once it faces you.
  - **It tracks harder** (`track_mult` 2): every swing's `track_speed` doubled, so a string's first hit turns 200°/s.
  - **It turns late in the recovery** (`recover_turn` 180°/s from `recover_turn_after` 0.35 s after the hitbox): the punish window right after a swing stays, the free walk round to its back doesn't.
  - **The side check:** the back-check from 60° off. Circling close, you are 60–100° off its front most of the time, so circling brings the turning cut within about 2 s.
  - Checked by the gear smoke (`paladin_strafed`): strafing round it at 1.3 m for 10 s, never attacking, every swing lands, 2° off at the hit (30° without the aim), and you never get its back. You still get there by rolling past a swing, or by breaking its stance.
- **The shield bash (2026-12-13):** the playtest after the aim had no backstabs, but the bash took over: 34 bashes, every one landed, 23 of its 59 swings cancelled, 15 of them followed by a heavy in the 0.8 s stagger. Its guard dropped 0.5 s before each swing and no enemy guarded mid-swing, and a bash's stagger went through everything. Three changes, all data any actor can use:
  - **Shield up through the wind-up** (`HollowAIData.guard_windup`, with `guard_drop` 0): it blocks from the front until its hitbox opens (not in a shield strike, no parry mid-swing). The guard layer is the left arm only, so the swing plays under it.
  - **Bashes bounce off a tower shield** (`GuardData.stops_bash`): no stance or stamina lost, the basher thrown back for 1 s (`bounced`: the parried clip, but not open to a riposte); out of a swing, the paladin answers with its guard counter. The player's tower shield does the same to the paladin's bash.
  - **Armor shortens a forced stagger** (`ArmorRules.stagger`, `ArmorTuning` "Forced stagger"): the bash's 0.8 s × (1 − armor poise / 80), × 0.3 in hyperarmor, none under 0.2 s. The paladin's plate (40 poise): 0.4 s from the side before its hyperarmor, nothing once it is on. Bare: 0.8 s / 0.24 s. The same rule applies to the player.
  - Checked by the gear smoke (`paladin_bounce_*`, `paladin_side_bash`).
- **No parry, no riposte of a parry.** It still ripostes a broken guard (`knight_riposte`), which is what the bash leads to.
- **Healing:** it punishes only within 3 m. Backing off to drink is safe, but it keeps walking.
- **Roll catch:** 0.15 s (the knight: 0.25 s).

### How you beat it

1. **From behind:** roll past a swing to its back and backstab, or take two lights and leave. Staying there brings the back-check; strafing round it brings the side check and aimed swings.
2. **Through the shield:** charged heavies and jump heavies break its stance, then riposte. A bash bounces off it.
3. **After its swings:** the overhead and the bash leave it open. The counter only comes if you keep hitting the shield (or bash it). A bash from its side before its hyperarmor still staggers it, briefly.
4. **Your own shield** parries its sword as any other enemy's.

### Getting up (all three enemies)

The playtest of 2026-12-11 found a loop: a charged heavy timed on the get-up floored any enemy again, forever. The fix adds no immunity; every hit that connects still counts.

- **The time on the floor varies:** 0.3 to 1.5 s, drawn each time (`down_min` / `down_max`), so the next charged heavy is a guess.
- **They turn to face you as they get up** (`wake_turn`, 480°/s from the start of the get-up, pivoting on the pelvis). The 2026-12-12 playtest looped the paladin from behind: it got up facing away, so its shield never came into play. Floored from behind, an enemy now stands facing you.
- **The blow spins them round** (MEL-wkhx, 2026-12-13): the turn read as the body sliding round on the floor, and hit from behind they fell backward into the player. Now a knockdown first turns them toward you (`fall_turn` 900°/s for the first `fall_turn_time` 0.25 s), so they fall away from you and land on their back facing you. Whatever turn is left (you walked round them, or a backstab's fall) waits until the pelvis is `wake_turn_height` 0.5 m up: they turn as they stand, never lying flat. The smoke checks it (`*_landed`: 0° off the player as the get-up starts, no turn while low).
- **The knight and the paladin get up behind the shield** (`wake_guard`), from 0.3 s into the get-up until 1 s after they stand. A charged heavy on it costs stance. Earlier in the get-up, it floors them again.
- **The hollow rolls back 2.2 m** three times in four (`wake_roll`), else gets up in place. Floored from behind, it rolls once it has turned to you, if that is before `wake_roll_by` (0.35 s). It can be hit in the roll.

Repeating one timing used to work every time. Now the best timing works about 1 time in 6 on the hollow and under 1 in 3 on the other two, from in front or from behind.

### Place and voice

- Home at (20, 0, 26), facing west. It is 52 m from the hollow and 47 m from the knight; both are over the 45 m that keeps fights one on one, which the smoke test already asserts for the first two and will for all three. The nearest training dummy is 20 m away.
- It uses the knight's recorded voice for now.

## 6. Tests

- **Unit:** `Equipment` (apply, swap, strip), weapon scales through `HitEvent.from_attack`, reach from the sockets, `HollowRules.guard_counter`, `turn_rate_max`, the enemy damage path with armor.
- **Smoke:**
  - `--smoke --only=gear`, a run of its own (the full arena smoke takes about 5 of its 8 minutes):
  - `_smoke_gear`: the player in `paladin.tres` has its stance, guard numbers and armor stats, then changes back.
  - `_smoke_paladin`: guard up while closing in; a blocked heavy costs stance and no HP; two blocked lights bring the counter; a bash breaks a held guard within two; sprinting round it gets behind; 12 heavies' worth of damage kills it.
- **Frame data:** regenerated and committed in phases B and D, with the paladin in the bodies and swings tables.
- **Performance:** the armor sets are about 51k triangles each, and this puts a second one on screen. Frame time before and after goes in the ticket.

## 7. Phases

| Phase | Result you can see | Playtest question |
|---|---|---|
| A. Shared gear | F8 puts you in the paladin's gear | "Does it look and move right on you?" |
| B. Weapon stats | the longsword hits harder and further | "Is the longsword a real choice?" |
| C. Shield fit | no plates through the shields | "Does the arm look right behind the board?" |
| D. The paladin | the fight | "Does moving beat it, and standing still lose?" |

A comes first. B and C are independent of each other. D needs A and B, and should come after C because its guard is on screen the whole fight.

## Left out

- **The longsword in two hands:** a new stance with its own clips. The UAL packs have none (MEL-kspe).
- **Weapon and shield weight in the equip load:** the tower shield already costs stamina through its guard numbers, and adding weight would push your current set from medium to heavy. It belongs with an equipment menu.
- **Different stats for the two plate sets:** paladin and knight pieces have equal numbers today, so choosing between them is looks only.
- **An equipment menu and picking gear up.** F8 stands in for it.
- **Armor on the knight and the hollow enemies:** now possible with one line in their loadouts. The knight would look identical to you while you wear the knight set.

## Decided (Boyd, 2026-12-10)

1. **The shield fix:** the boards move out from the arm; the armor isn't edited.
2. **HP 240 behind 40% armor:** kept, a fight about a third longer than the knight's.
3. **No immunity on the get-up** (2026-12-11): enemies vary and defend their get-up instead.
4. **The longsword's attacks keep the arming sword's speed.** Its cost is stamina.
