# Context attacks: running, rolling, backstep, charged heavy, guard counter

Conventions used throughout:
- FromSoftware animation (TAE) frame data is authored at **30 fps** (1 frame = 33.3 ms). "f" = 30 fps frame; the 60 fps figure is ×2; seconds = f / 30. ([ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic): "All data is given in frames at 30 FPS, 1 frame = 33 ms")
- Frame numbers are counted from the first frame of the animation (the frame the input is accepted), so "active 13" means the hitbox goes live 13 f = 0.433 s after the attack starts.
- "MV" = motion value, a % multiplier on weapon attack rating (100 = basic first light). ([ER Motion Values sheet, Info tab](https://docs.google.com/spreadsheets/d/1j4bpTbsnp5Xsgw9TP2xv6d8R4qk0ErpE9r_5LGIDraU))
- Reference weapon: Elden Ring **Longsword / Lordsworn's Straight Sword** (Straight Sword class, animation set `a023`). All ER straight swords share these animations, except where noted.

Primary data sources (all fetched and parsed directly, not from snippets):
- **ER MV / poise / stamina**: community-datamined "ER – Motion Values and Attack Data (App Ver. 1.17.2)" Google Sheet — tabs *Motion Values* (gid 0), *Poise Damage MVs* (gid 1213023409), *Stamina Cost* (gid 1587575206). Post-1.09, post-DLC. [Sheet](https://docs.google.com/spreadsheets/d/1j4bpTbsnp5Xsgw9TP2xv6d8R4qk0ErpE9r_5LGIDraU)
- **ER frame data (active frames, cancel windows, i-frames)**: TAE dump behind the Elden Ring Frame Data Explorer, file `108/data-bundle.json`. [Repo](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data) / [Explorer](https://er-frame-data.nyasu.business). Version caveat: the weapon lists contain no Shadow of the Erdtree swords, so this is pre-DLC data; the exact app version of the "108" folder is not stated (see Gaps, Q1).
- **ER input routing**: community-decompiled player behaviour script `c0000.hks`. [ividyon/EldenRingHKS](https://github.com/ividyon/EldenRingHKS) (line numbers below refer to `c0000.hks` at HEAD as fetched 2026-12-05).

---

## Q1. Running attack: sprint requirement, grace window, startup, distance, damage, stamina, recovery

### Takeaway
In Elden Ring there is **no minimum sprint duration** in the behaviour script. R1 becomes the running attack whenever the locomotion state is at sprint speed (`MoveSpeedIndex == 2`) when the input is processed. There is **no grace window once the sprint ends**: the dash-stop state routes R1 to a normal light 1. The straight sword running R1 hits at **17 f (0.567 s)**, which is 4 f slower than the standing R1 (13 f). It does **1.05× light damage** (MV 105), costs **15 stamina** against 12 for a light, deals the same poise damage as a light, recovers to dodge at 31 f (1.03 s), and continues into **light 2** of the R1 chain.

### Cited Findings
**Input condition / routing (ER, `c0000.hks`)**
- In the locomotion handler `MoveCommonFunction`, `speed = GetVariable("MoveSpeedIndex")`; `if speed == 2 then r1 = "W_AttackRightLightDash"; r2 = "W_AttackRightHeavyDash"` (two-handed: `W_AttackBothDash` / `W_AttackBothHeavyDash`). Otherwise R1 is `W_AttackRightLight1`. — [c0000.hks L7296–7362](https://github.com/ividyon/EldenRingHKS)
- `MoveSpeedIndex` is set to 2 in `SpeedUpdate()` as soon as the stick level exceeds 1.1 (the sprint level). It is set to 1 for a run when stick > 0.6 (or 0.4 with toggle-dash) and to 0 when stopped. No timer or minimum-duration check gates index 2. At 0 stamina (SpEffect 100020) sprint falls back to index 1. Sprinting also calls `LockonFixedAngleCancel`. — [c0000.hks L18205–18288](https://github.com/ividyon/EldenRingHKS)
- The dash-stop state (`DashStop_onUpdate` → `StopCommonFunction(TRUE)`) builds its attack with `r1 = "W_AttackRightLight1"` (or the stealth attack). A press during the sprint-stop skid therefore gives a **normal light 1, not a running attack**. — [c0000.hks L7209–7245, L8056–8064](https://github.com/ividyon/EldenRingHKS)
- One limited carry-over exists: in the weapon-change and hand-change states the running attack is still chosen if `GetSpEffectID(100002)` (apparently the "dashing" state effect) is active **and** the sprint button is still held (`ActionDuration(ACTION_ARM_SP_MOVE) > 0`). — [c0000.hks L7711, L7764](https://github.com/ividyon/EldenRingHKS)
- After the running attack, the next R1 is `W_AttackRightLightSubStart`, which resolves to `W_AttackRightLight2` unless the TAE sets a "Light Sub Start Type" SpEffect (135–138). The next R2 is `W_AttackRightHeavy1Start` (heavy 1). — [c0000.hks `AttackRightLightDash_onUpdate` L9182–9190; SubStart resolution L1800–1812](https://github.com/ividyon/EldenRingHKS)
- The official guide lists R1/R2 as usable "while running, jumping, after rolling, after backstepping, or from a crouch". — [Bandai Namco, ER Combat Guide](https://www.bandainamcoent.com/news/elden-ring-introduction-part-4-combat-guide)

**Timing (ER straight sword, TAE, 30 fps)** — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)

| Attack (1h) | Active f | Active s | 60 fps | Chain R1 from | Dodge from | Move from | Anim length |
|---|---|---|---|---|---|---|---|
| R1 1 (reference) | 13–16 | 0.433–0.533 | 26–32 | 21 (0.70 s) | 24 (0.80 s) | 29 (0.97 s) | 83 |
| R1 2 | 13–15 | 0.433–0.50 | 26–30 | 23 | 22 (0.73 s) | 28 | 75 |
| R1 3 | 13–16 | 0.433–0.533 | 26–32 | 20 | 23 | 28 | 81 |
| **Running R1** | **17–20** | **0.567–0.667** | 34–40 | 32 (1.07 s) | **31 (1.03 s)** | 38 (1.27 s) | 84 |
| Running R2 | 19–22 | 0.633–0.733 | 38–44 | 39 | 37 (1.23 s) | 45 (1.50 s) | 90 |

- The PvP Lexicon gives the straight sword 1h R1 as **8 frames of recovery to dodge** after the active frames end. This matches the TAE above (active ends at 16, dodge at 24). — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)
- The 2h running R1/R2 and the other running attacks have the same structure. Running R1 and R1 1 both carry `damageLevel` 1 (light hitstun). Running R2 is `damageLevel` 2. — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)

**Damage / poise / stamina (ER 1.17.2, Longsword & Lordsworn's)** — [ER MV sheet](https://docs.google.com/spreadsheets/d/1j4bpTbsnp5Xsgw9TP2xv6d8R4qk0ErpE9r_5LGIDraU)
- MV: 1h R1 chain 100/101/102/103/110. **1h Running R1 105**. 1h Running R2 120. 2h Running R1 110, 2h Running R2 125.
- Poise-damage MV (straight sword base poise 5): R1 100 (= 5). **Running R1 100** (same as a light). Running R2 200 (= 10, same as an uncharged R2). 2h multiplies lights by 1.3 and heavies by 1.1.
- Stamina cost: 1h R1 12, **1h Running R1 15**, 1h Running R2 20 (= normal R2). 2h: R1 15, running R1 18, running R2 24.
- Fextralife: running attacks generally deal the same stance damage as the matching standing attack. The exception is greatsword-class running heavies, which deal less. — [Fextralife Stance](https://eldenring.wiki.fextralife.com/Stance)

**Patch history**
- Patch 1.09 (general balance, not PvP-only): "Increased running attacks speed and reduced attack recovery time" for Straight Sword / Curved Sword / Katana / Twinblade / Axe / Hammer / Halberd. The same patch increased "the first attack speed" for Straight Sword / Curved Sword / Whip and "the speed of guard counters" for Straight Sword and many others. — [Bandai Namco, Patch Notes 1.09](https://bandainamcoent.com/news/elden-ring-patch-notes-v1-09)

**Other games**
- DS3 (older data, poise only, not damage): straight sword running R1 poise damage is ×1.1 of a 1h R1 (15.4 vs 14). The rolling R1 is ×1.0 (14), the R2 ×1.3 (18.2) and the charged R2 ×1.55 (21.7). — [DS3 Poise Damage sheet](https://docs.google.com/spreadsheets/d/1HAnf7IjvUMH20VINaDfqP4ORAlzCSIiBWFK6EbPTgGc)
- DS3 player tech (GameFAQs): running while blocking, then releasing everything and pressing R1, still gives a running attack. Holding L1 after stopping is reported to "save" the running attack indefinitely. This suggests DS3 keeps a "was sprinting" state alive while guarding, which is a much looser grace than ER's. Anecdotal; not frame-measured. — [GameFAQs DS3 thread](https://gamefaqs.gamespot.com/boards/168566-dark-souls-iii/74027009)

### Inferences
- **Spec for the prototype.** Gate the running attack on "currently in sprint locomotion" (prototype sprint = 7 m/s), not on a sprint timer. ER needs no minimum duration because reaching sprint already takes a hold of the sprint/dodge button, which disambiguates it from a roll tap. If the prototype's sprint engages instantly, add a small minimum sprint time (e.g. 0.2–0.3 s) so a single walking frame at sprint speed doesn't change the move. That figure is a design suggestion, not FromSoft data.
- **Grace window.** ER gives none once the stop skid begins. A short optional grace (≈ 0.1–0.15 s, 3–4 f@30) after sprint release would feel forgiving, but it departs from ER behaviour. If you add it, put it in `data/` as a tunable.
- **Relative to the prototype's light (~0.87 s total).** ER's R1 1 reaches "Move" cancel at 0.97 s and dodge at 0.80 s. Its running R1 is about 0.13 s slower to hit (0.567 s vs 0.433 s) and about 0.23 s slower to dodge-cancel (1.03 s vs 0.80 s). A running attack spec of hit ≈ 0.55–0.6 s, dodge-cancel ≈ 1.0 s and end ≈ 1.25 s keeps the same proportions against the prototype light.
- **Numbers to put in `ActionData`:** damage ×1.05 of light 1, poise ×1.0 of a light, stamina ×1.25 of a light (15/12), hitstun "light". On the next R1, route to light 2.
- Because 1.09 sped up straight-sword running attacks but the TAE frames are identical across the 1.06, 1.08 and "108" data folders, the speed-up was probably applied as a playback-rate change rather than TAE edits. The true post-1.09 running R1 is therefore probably a little faster than 17 f. This is an inference; see Gaps.

### Gaps
- **Travel distance** of the running attack (root motion) is not in any source found. FromSoft stores it in the animation root motion, which these dumps don't record. Measure it from the prototype's own clip, or estimate it from video. Not found.
- **Exact post-1.09 speed.** The frame-data repository's "108" folder is pre-DLC, but its exact app version is not stated. The guard-counter TAE differs from the 1.06/1.08 folders (see Q4), so "108" is a later build, but whether it is before or after 1.09, and how 1.09's "speed increase" was implemented, could not be confirmed.
- No reliable frame data was found for DS3 or Lies of P running attacks, or for whether Lies of P gates them on sprint time.
- The engine-side hold threshold for engaging sprint (dodge-button hold time before sprint) is not in the HKS. It is handled in native code or params and was not found.

---

## Q2. Rolling attack and backstep attack: input window, speed vs light, damage, chaining

### Takeaway
In ER the rolling attack is whatever R1 is processed while still in the **roll state**. The roll accepts an attack cancel from **frame 20 (0.667 s) of a medium roll**, frame 18 for a light roll and frame 23 for a heavy roll. Earlier presses are buffered and come out at that frame. The window lasts until the roll hands off to locomotion: the "Move" cancel at frame 22 if the stick is held, otherwise the end of the 60 f roll animation. The straight-sword rolling R1 is **faster than a normal light**: it hits at 11 f (0.367 s) against 13 f, but deals **0.90× damage** (MV 90) and costs 10 stamina. The backstep R1 hits at 16 f (0.533 s), also with MV 90 and 10 stamina. Both continue into **light 2**.

### Cited Findings
**Routing (ER `c0000.hks`)**
- `Rolling_onUpdate` and `Rolling_Selftrans_onUpdate` call `EvasionCommonFunction(..., "W_AttackRightLightStep", "W_AttackRightHeavy1Start", ...)`, so R1 from a roll is the rolling attack (`LightStep`). R2 from a roll is a **normal heavy 1** (there is no rolling heavy). — [c0000.hks L8172–8220](https://github.com/ividyon/EldenRingHKS)
- `DefaultBackStep_onUpdate` calls `EvasionCommonFunction(..., "W_AttackRightBackstep", "W_AttackRightHeavy1Start", ...)`, so R1 from a backstep is the backstep attack and R2 is a normal heavy 1. — [c0000.hks L8228–8237](https://github.com/ividyon/EldenRingHKS)
- `AttackRightLightStep_onUpdate` (rolling attack) and `AttackRightBackstep_onUpdate` both set the next R1 to `W_AttackRightLightSubStart`, which resolves to `W_AttackRightLight2` by default. They fall back to `W_AttackRightLight1` only if `g_ComboReset` is set, which happens when stamina reached 0. — [c0000.hks L9153–9161, L9379–9387, L1664–1669, L1800–1812](https://github.com/ividyon/EldenRingHKS)
- With dual (paired) weapons, the rolling and backstep R1 map to separate `W_AttackDualRolling` / `W_AttackDualBackStep` animations. — [c0000.hks L2077–2083](https://github.com/ividyon/EldenRingHKS)

**Roll cancel windows (ER, TAE `a000_0271xx`, 30 fps)** — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)

| Roll | i-frames | Attack (RightAttack) from | Roll again from | Move from | Block from | Anim length |
|---|---|---|---|---|---|---|
| Light (≤30% load) | 0–13 (+13–16 band) | **18 (0.60 s)** | 21 | 22 | 25 | 60 |
| Medium | 0–13 (+13–16 band) | **20 (0.667 s)** | 21 | 22 (0.733 s) | 25 | 60 |
| Heavy | 0–12 (+12–15 band) | **23 (0.767 s)** | 28 | n/a | n/a | 84–89 |

- The PvP Lexicon independently gives light/medium roll i-frames as 13 and heavy roll as 12. — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)
- Player reports describe ER's buffer as storing an attack pressed mid-roll "until your character is done rolling", which fires it at the first actionable frame. — [Steam: Roll buffer thread](https://steamcommunity.com/app/1245620/discussions/0/3183486955451011912/) (forum; anecdotal)

**Attack timing (ER straight sword)** — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)

| Attack (1h) | Active f | Active s | 60 fps | Chain R1 from | Dodge from | Move from | Anim length |
|---|---|---|---|---|---|---|---|
| R1 1 (reference) | 13–16 | 0.433–0.533 | 26–32 | 21 | 24 (0.80 s) | 29 | 83 |
| **Rolling R1** | **11–14** | **0.367–0.467** | 22–28 | 21 (0.70 s) | 23 (0.767 s) | 30 (1.0 s) | 65 |
| **Backstep R1** | **16–19** | **0.533–0.633** | 32–38 | 26 (0.867 s) | 26 (0.867 s) | 36 (1.2 s) | 90 |

- The rolling R1 is a **pierce** (thrust) attack. R1 1 and the backstep R1 are "Standard". Broadsword and Cane Sword are excluded from this rolling animation and use their own slash rolling attack, described as "slightly quicker than normal". — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data); [wiki.gg Straight Swords](https://eldenring.wiki.gg/wiki/Straight_Sword)

**Damage / poise / stamina (ER 1.17.2)** — [ER MV sheet](https://docs.google.com/spreadsheets/d/1j4bpTbsnp5Xsgw9TP2xv6d8R4qk0ErpE9r_5LGIDraU)
- MV: **1h Rolling R1 90, 1h Backstep R1 90** (2h: 95 / 95; Broadsword 2h rolling 93). Katana backstep is 95 (2h 100).
- Poise MV: rolling and backstep R1 100 (same as a light, = 5 poise for a straight sword).
- Stamina: rolling R1 **10**, backstep R1 **10** (vs R1 12). 2h: 13 / 13 (vs 15).
- DS3 (older): rolling R1 poise ×1.0 of R1, matching ER's design. — [DS3 Poise sheet](https://docs.google.com/spreadsheets/d/1HAnf7IjvUMH20VINaDfqP4ORAlzCSIiBWFK6EbPTgGc)

### Inferences
- **Effective rolling-attack window.** The input can be pressed at any time during the roll (it's buffered) and comes out at frame 18–23 depending on roll weight. After that, the window stays open only while the character is still in the roll state. If the player is holding a direction, the roll leaves to locomotion at frame 22, about 2 f (67 ms) after the attack cancel opens, so in practice the window is "during the roll or within ~0.07 s of its end". If the stick is neutral, the roll's recovery runs to frame 60 (2.0 s) and the rolling attack stays available for the whole recovery.
- **Prototype mapping.** The prototype roll is 0.7 s with 0.43 s i-frames, which matches ER's medium roll almost exactly (13 i-frames = 0.433 s; attack cancel 0.667 s; move cancel 0.733 s). Suggested spec:
  - `roll.cancel_to_attack = 0.60–0.67 s`, with buffered R1 → `rolling_attack`.
  - Rolling-attack window: until the roll exits, plus a post-roll grace of about 0.1 s (3 f) when the stick is held. ER gets that grace implicitly from the 20→22 gap.
  - Rolling attack: hit at about 0.37 s, dodge-cancel at 0.77 s, end at 1.0–1.1 s, damage ×0.9, poise ×1.0, stamina ×0.83 of a light. Its next-R1 routes to light 2.
  - R2 out of a roll stays a normal heavy 1.
- **Backstep.** ER's backstep attack is slower than a light (hit 0.533 s vs 0.433 s) and recovers later (dodge 0.867 s). Design intent: a punish after evading backwards, which has to cover the distance closed. Same damage as the rolling attack (×0.9).
- Rolling and backstep attacks are **combo openers that skip light 1**. In ER, R1 after them is light 2, the same as after a running attack or guard counter. This keeps the "context attack → normal string" flow and is cheap to implement as `next_light = light_2`.

### Gaps
- **Backstep cancel window.** I could not confidently identify the generic backstep animation ID in the TAE dump (candidates `a000_027140–027143`: i-frames 0–13, all cancels from 22 f, or 19 f at light load; length 71 f). These numbers are plausible for a backstep but unverified.
- **Rolling-attack and backstep-attack travel distance** is not available (root motion is not in the dumps).
- The meaning of the second i-frame band (13–16) on rolls is not explained by the dataset. It may be a light-load extension or a partial-invulnerability band. Unverified.
- No frame-accurate data was found for DS3 / Lies of P rolling-attack windows.

---

## Q3. Charged heavy: threshold, max charge, multipliers, poise, hyperarmor, early release, stamina, how the charge is animated

### Takeaway
ER's charged heavy is **binary, not progressive**. Pressing R2 starts the full charged animation. Releasing R2 while the TAE "charging" window is open (frames **10–24, 0.33–0.80 s** on straight-sword 1h heavy 1) branches to the uncharged heavy. Holding past it plays the charged strike, which hits at **35 f (1.17 s)**. So the charge is an authored windup inside one animation, not a held or looped frame. Charged = **MV 160 vs 125 uncharged (×1.28; ×1.6 of a light)**, **poise ×3 of the uncharged heavy (30 vs 10)**, stamina **30 vs 20**. No hyperarmor is flagged on straight-sword heavies in the TAE dump. Release before the window opens still fires the uncharged heavy (the press commits to an attack). There is no feint on straight swords.

### Cited Findings
**Mechanism (ER `c0000.hks`)**
- `AttackRightHeavy1Start_onUpdate`: `if 0 >= env(ActionDuration, ACTION_ARM_R2) and (env(GetGeneralTAEFlag, TAE_FLAG_CHARGING) == 1 or env(GetSpEffectID, 100280) == TRUE) then ExecEventAllBody("W_AttackRightHeavy1End")`. In other words, while R2 is released and the TAE marks the charging window, the game jumps to the "End" (uncharged release) animation. Otherwise the Start animation keeps playing into the charged swing. — [c0000.hks L9246–9262](https://github.com/ividyon/EldenRingHKS)
- From heavy 1 (charged or not), the next R2 is `W_AttackRightHeavy2Start` (heavy 2, which has its own charge) and the next R1 is light 2 (`LightSubStart`). — [c0000.hks L9246–9280](https://github.com/ividyon/EldenRingHKS)
- If R2 and the sprint/dodge button are both held during SpEffect 100290, a weapon-specific "Special" heavy plays instead (only on certain weapons). — [c0000.hks L9248–9251](https://github.com/ividyon/EldenRingHKS)

**Timing (ER straight sword 1h, TAE 30 fps)** — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)

| Animation | Charge-release window (SpEffect 100280) | Active f | Active s | Dodge from | Chain from | Move from | Length |
|---|---|---|---|---|---|---|---|
| Charged R2 1 (`030500`, full anim) | **10–24 (0.333–0.80 s)** | **35–38** | **1.167–1.267** | 50 (1.667 s) | 50 | 61 (2.03 s) | 111 |
| R2 1 uncharged release (`030505`, entered on release) | n/a | 10–13 *of this anim* | n/a | 25 | 25 | 32 | 69 |
| Charged R2 2 (`030510`) | 12–27 (0.40–0.90 s) | 40–43 | 1.333–1.433 | 63 | 65 | 71 | 105 |
| 2h Charged R2 1 (`032500`) | 12–28 | 38–42 | 1.267–1.40 | n/a | n/a | n/a | n/a |
| 2h R2 1 uncharged (`032505`) | n/a | 8–11 of this anim | n/a | n/a | n/a | n/a | n/a |

- The heavy has a "HeavyAttackOnly" cancel at 47–50 f on the charged anim and 21–25 f on the uncharged anim, an early window where only a follow-up heavy is accepted. — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)

**Damage / poise / stamina (ER 1.17.2)** — [ER MV sheet](https://docs.google.com/spreadsheets/d/1j4bpTbsnp5Xsgw9TP2xv6d8R4qk0ErpE9r_5LGIDraU)
- MV, Longsword / Lordsworn's: 1h R2 125 / 125, **1h Charged R2 160 / 160**; 2h R2 130, 2h Charged 165. Broadsword: 120 → 155. Claymore (greatsword, comparison): 125 → 165 (2h 130 → 170). Dagger: 120 → 150.
- Poise MV (base 5): R2 200 (= 10), **Charged R2 600 (= 30)**, Guard Counter 600 (= 30), R1 100 (= 5). 2h: 220 / 660.
- Stamina: R2 20, **Charged R2 30**, R1 12. 2h: 24 / 36 / 15.
- Fextralife's averaged stance table for Straight Swords / Katanas etc. gives Light 5, Heavy 10, **Charged Heavy 30**, **Guard Counter 30**, Jumping Heavy 20. It notes that fully charged heavies and guard counters "deal the most stance damage", and that two-handing adds +10% to heavies and guard counters and +30% to lights. — [Fextralife Stance](https://eldenring.wiki.fextralife.com/Stance)
- `damageLevel` (hitstun tier): charged and uncharged R2 = 2; R1 = 1. — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)
- Feints: the MV sheet has "Charged R2 Feint" columns, but they are empty for Longsword and other straight swords. Feints exist only on some weapon classes. — [ER MV sheet](https://docs.google.com/spreadsheets/d/1j4bpTbsnp5Xsgw9TP2xv6d8R4qk0ErpE9r_5LGIDraU)

**Hyperarmor**
- In the TAE dump, `hyperArmour` ranges appear on Colossal Sword / Colossal Weapon / some Hammer heavies, e.g. Colossal Sword charged R2 HA 29–49 / 23–54 f. None appear on Straight Sword R2 or charged R2. However, Greatsword heavies also show none, while players widely report greatsword hyperarmor, so the field may not capture every source of hyperarmor. — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)
- The PvP Lexicon describes hyperarmor as "increased poise during the attack" given by heavy weapons, with no numbers. — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)

**DS3 (older, poise only)**
- Straight sword poise: R2 ×1.3 and charged R2 ×1.55 of the 1h R1 (14 → 18.2 → 21.7). 2h charged is ×1.65 (23.1). — [DS3 Poise sheet](https://docs.google.com/spreadsheets/d/1HAnf7IjvUMH20VINaDfqP4ORAlzCSIiBWFK6EbPTgGc)

**Lies of P (qualitative only)**
- Charged heavies are the stagger finisher. Fextralife: charge attacks "can stagger enemies and quickly raise their Groggy Points". The loop is perfect guards to build the hidden stagger bar → the enemy's health bar flashes white → a charged heavy staggers → a fatal attack. — [Fextralife Lies of P Combat](https://liesofp.wiki.fextralife.com/Combat); [Twinfinite](https://twinfinite.net/guides/how-to-stagger-enemies-for-fatal-strikes-in-lies-of-p/) (via search summary)

### Inferences
- **How the charge is animated in ER.** The "charge" is a single authored windup clip. The release decision is a time window inside it (0.33–0.80 s), not a frozen frame or loop. If the player holds R2 past the window, the clip simply continues into the charged swing. There is no indefinite hold and the charge is never interrupted.
- **Uncharged timing (derived).** If R2 is released before frame 10, the branch happens at frame 10. The uncharged clip's hitbox is at its own frame 10, so a tap-heavy hits at about 20 f (0.67 s) after the press. Releasing at frame f in [10, 24] gives a hit at about f+10. The worst case is f = 24 → 34 f, which is barely faster than the full charge at 35 f. So a late release is a near-max-time strike with uncharged damage, which is a deliberate risk/reward trade. This assumes the "End" clip starts at frame 0 on transition; not verified in-engine.
- **Spec for the prototype (current heavy ~1.49 s, HA 0.3–0.73 s).** Treat the current heavy as the uncharged version and add:
  - `charge_window = [0.33, 0.80] s` of action time: releasing R2 inside it branches to the uncharged swing; holding through 0.80 s commits to the charged swing.
  - Charged hit at about 1.17 s, dodge-cancel at about 1.67 s, end about 2.0 s.
  - Damage ×1.28 of the uncharged heavy (≈ ×1.6 of light 1), poise ×3 of the uncharged heavy, stamina ×1.5 of the uncharged heavy.
  - Animation: play the windup at 1× and let the clip carry the "charge pose". If the asset only has one heavy clip, slow its playback (e.g. 0.5×) over the windup segment between the window start and the swing, or hold a pose with additive tremble. Both are prototype choices, not FromSoft data.
  - Hyperarmor: ER straight swords apparently lack it (with the caveat above). The prototype's existing heavy hyperarmor (0.3–0.73 s) already exceeds ER for this weapon class. If you keep it, extend it through the charge (0.3 s → swing) so a charging player isn't trivially interrupted, or drop it to match ER and let the charge be a real commitment.
- Binary charge (two discrete outcomes) is simpler to tune and to read than a continuous multiplier. ER, DS3 and the MV data all use two discrete values per heavy (uncharged / charged).

### Gaps
- No source gave a **continuous charge multiplier**. ER data only has the two discrete values; confirmed for ER, not checked for DS3, Lies of P or Sekiro.
- **Lies of P** charge time, charged-heavy damage multiplier, and whether charging has hyperarmor: no reliable numeric source found (only guides and forum posts).
- **Hyperarmor on ER straight-sword charges** is uncertain (see the dataset caveat above). The poise-bonus value of ER hyperarmor was not found.
- Whether 1.09+ changed straight-sword heavy timing via playback rate (1.09 notes mention "first attack speed" only) is unverified.

---

## Q4. Guard counter (ER), Lies of P perfect-guard follow-ups, Sekiro deflect → attack

### Takeaway
ER's guard counter is **R2 pressed inside a window that the guard-hit (block-stun) animation opens via TAE SpEffect 174 "Guard Counter: Window"**, extended by SpEffect 173 "Guard Counter: End". While the window is open, **any other attack request is discarded ("mulched")**, so R1 cannot accidentally fire. That is how the game distinguishes the counter from a normal heavy: an R2 during block-stun is always the counter. The straight-sword 1h guard counter hits at **18 f (0.60 s)**, does **MV 125 (= uncharged heavy damage)** with **poise 600 % (= a fully charged heavy, 30)**, costs **20 stamina** (= an uncharged heavy), and continues into light 2.

### Cited Findings
**Mechanism (ER `c0000.hks`, inside `ExecAttack`)**
- Comments in the decompile name SpEffect `173 "[HKS] Guard Counter: End"` and `174 "[HKS] Guard Counter: Window"`. If either is active, or `isAfterAdditiveJustGuard` is true (guard layer active with SpEffect 102020), and `ActionRequest(ACTION_ARM_R2)` is true and the weapon isn't a staff/bow/crossbow, the game plays `W_AttackRightHeavyCounter` (1h) or `W_AttackBothHeavyCounter` (2h). — [c0000.hks L1740–1768](https://github.com/ividyon/EldenRingHKS)
- "Otherwise, if in Guard Counter Window, mulch the request": if SpEffect 174 is active and the input wasn't R2, `ExecAttack` returns FALSE, so the attack request is dropped. — [c0000.hks L1764–1767](https://github.com/ividyon/EldenRingHKS)
- After a guard counter, the next R1 is light 2 (`LightSubStart`) and the next R2 is heavy 1. — [c0000.hks `AttackRightHeavyCounter_onUpdate` L9988–9999](https://github.com/ividyon/EldenRingHKS)
- Any weapon or shield that can block can guard counter, including when two-handed. Only the right-hand weapon (or the two-handed weapon) performs it. — [wiki.gg Guard Counter](https://eldenring.wiki.gg/wiki/Guard_Counter); input "Immediately after guarding an incoming attack ... press Strong Attack". — [Fextralife Attacks](https://eldenring.wiki.fextralife.com/Attacks)

**Timing (ER straight sword, TAE 30 fps)** — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)

| Attack | Data folder | Active f | Active s | 60 fps | Dodge from | Chain from | Move from | Length |
|---|---|---|---|---|---|---|---|---|
| 1h Guard Counter | 1.06 / 1.08 | 17–21 | 0.567–0.70 | 34–42 | 33 (1.10 s) | 33 | 37 (1.23 s) | 75 |
| 1h Guard Counter | "108" | **18–21** | **0.60–0.70** | 36–42 | **34 (1.133 s)** | 34 | 40 (1.333 s) | 83 |
| 2h Guard Counter | "108" | 23–26 | 0.767–0.867 | 46–52 | 37 | 39 | 43 | 70 |
| (compare) 1h R2 uncharged | n/a | ≈ 20 f after press (derived, Q3) | ≈ 0.67 s | n/a | n/a | n/a | n/a | n/a |
| (compare) 1h Charged R2 | n/a | 35–38 | 1.17 s | n/a | 50 | 50 | 61 | 111 |

- Wikis say the counter is "usually faster than the typical heavy attack" / "much faster than typical strong attacks". — [wiki.gg Guard Counter](https://eldenring.wiki.gg/wiki/Guard_Counter); [Fextralife Attacks](https://eldenring.wiki.fextralife.com/Attacks)
- Patch 1.09 "Increased the speed of guard counters" for Straight Sword, Greatsword, Colossal Sword, Great Curved Sword, Katana, Twinblade, Axe, Greataxe, Flail, Great Hammer, Spear, Great Spear and Halberd (general balance). — [Bandai Namco, Patch Notes 1.09](https://bandainamcoent.com/news/elden-ring-patch-notes-v1-09)

**Damage / poise / stamina (ER 1.17.2)** — [ER MV sheet](https://docs.google.com/spreadsheets/d/1j4bpTbsnp5Xsgw9TP2xv6d8R4qk0ErpE9r_5LGIDraU)
- MV: **1h Guard Counter 125** (Longsword, Lordsworn's, Broadsword, Short Sword), 2h 130. These equal the uncharged R2 (125/130). Katana (Uchigatana) GC is 140 / 145.
- Poise MV: **GC 600 (= charged R2)**, 2h 660. Fextralife's table likewise lists Charged Heavy 30 = Guard Counter 30 for straight swords. — [Fextralife Stance](https://eldenring.wiki.fextralife.com/Stance)
- Stamina: **GC 20** (= R2 20), 2h 24. (Uchigatana's GC cost is listed as 12 / 13, an outlier.)
- `damageLevel` 2 (heavy hitstun). — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)
- Guides note the trade-off: stamina is spent absorbing the block, and there is a brief vulnerability between block and counter. The counter can be interrupted by multi-hit strings. — [Fextralife Attacks](https://eldenring.wiki.fextralife.com/Attacks); [Gamerant](https://gamerant.com/elden-ring-how-to-guard-counter/) (via search summary)
- A player estimate puts the window at "roughly one second". This is a forum estimate, not data. — [Steam: Guard Countering thread](https://steamcommunity.com/app/1245620/discussions/0/5706632550011351123/?l=english) (via search summary)

**Lies of P (qualitative)**
- A Perfect Guard negates all damage and builds the enemy's hidden stagger (groggy) bar faster than damage does. It also charges Fable slots. Some weapon handles' Fable Arts act as an immediate counter or parry with high stagger. The canonical punish is to wait for the white flash on the health bar, then use a charged heavy, then a fatal attack. — [Fextralife Lies of P Combat](https://liesofp.wiki.fextralife.com/Combat); [VideoGamer, Fable Arts](https://www.videogamer.com/guides/lies-of-p-fable-arts); [GameSkinny](https://gameskinny.com/tips/lies-of-p-how-to-stagger-enemies-effectively) (via search summaries)

### Inferences
- **How ER distinguishes the counter from a heavy.** It doesn't need to compare inputs. During the block-stun animation the TAE opens a dedicated window in which R2 maps to the counter animation and every other attack input is thrown away. This is the cleanest spec for the prototype:
  - On a successful (non-perfect) block, the guard-hit reaction plays.
  - From about frame 0 (plus the existing input buffer) to the end of the reaction plus a tail (the "End" window), R2 → `guard_counter`.
  - R1 during the main window is ignored.
  - In the tail ("End"), R2 still counters, and other inputs are allowed through.
- **Numbers for the prototype (relative to its heavy):** damage = uncharged heavy (×1.25 of light 1); poise = fully charged heavy (×3 of the uncharged heavy); stamina = uncharged heavy; hit at about 0.57–0.60 s (≈ 40 % of the prototype heavy's 1.49 s); dodge-cancel about 1.1 s; end about 1.25–1.35 s; heavy hitstun; next R1 → light 2.
- **Perfect guard interaction.** ER's `isAfterAdditiveJustGuard` branch (SpEffect 102020 while the upper-body guard layer is active) suggests a "just guard" also opens the counter. The prototype already has perfect guard, so let a perfect guard open the same counter window, possibly with a bonus such as faster startup or more poise in Lies of P style. That bonus is a design choice, not sourced.
- **Window length.** Because the window is defined by the block-stun clip, its length scales with how hard the blocked hit was. A reasonable prototype default is about 0.5–0.8 s total (TBD by feel). The only external figure is a forum estimate of about 1 s, which is weak evidence.

### Gaps
- **The exact frame length of ER's guard-counter window** (SpEffect 174/173 ranges in the guard-hit TAE) was not found: the frame-data dump doesn't include guard-reaction animations. A precise number would need the guard-hit TAE (e.g. via the raw TAE in [EldenRingDatabase/er-animation-data-diff](https://github.com/EldenRingDatabase/er-animation-data-diff), not checked).
- The "108" GC data is about 1 f *slower* than the 1.06/1.08 data, which contradicts 1.09's "speed increased" unless the speed-up was applied through playback rate. Unresolved.
- **Sekiro deflect → attack.** No source was fetched within budget. No numbers on the deflect window or on whether the post-deflect attack is a special animation; leave as a gap.
- **Lies of P perfect-guard window and counter frame data**: no numeric source found.

---

## Q5. Combo routing after context attacks

### Takeaway
In ER every context attack (running, rolling, backstep, guard counter, and uncharged or charged heavy) **feeds the next R1 into the second step of the light chain** (`LightSubStart` → light 2 by default), not light 1. Heavies alternate heavy 1 → heavy 2 → heavy 1. R2 after a roll or backstep is a plain heavy 1. Stamina hitting 0 resets the combo to light 1.

### Cited Findings
- `AttackRightLightStep` (rolling), `AttackRightLightDash` (running R1), `AttackRightHeavyDash` (running R2), `AttackRightBackstep`, `AttackRightLightStealth`, `AttackRightHeavyCounter` (guard counter) and `AttackRightHeavy1Start` / `Heavy1End` (heavy 1 charged / uncharged) all set the next R1 to `W_AttackRightLightSubStart`, unless `g_ComboReset == TRUE`, in which case it is `W_AttackRightLight1`. — [c0000.hks L9153–9200, L9246–9270, L9379–9387, L9988–9999](https://github.com/ividyon/EldenRingHKS)
- `LightSubStart` resolution: if TAE SpEffect 135/136/137/138 is active, it sets `AttackLightSubStartType` 0–3 (a weapon-specific alternate follow-up). Otherwise `r1 = "W_AttackRightLight2"`. — [c0000.hks L1796–1812](https://github.com/ividyon/EldenRingHKS)
- `g_ComboReset` is set when stamina ≤ 0 (with `StaminaComboResetTest`) and cleared at each successful `ExecAttack`. — [c0000.hks L1664–1691](https://github.com/ividyon/EldenRingHKS)
- From heavy 1, R2 → `W_AttackRightHeavy2Start`. From heavy 2, R1 → light 1 and R2 → heavy 1. — [c0000.hks L9246–9280](https://github.com/ividyon/EldenRingHKS)
- From running, rolling and backstep attacks and the guard counter, R2 → `W_AttackRightHeavy1Start`. — [c0000.hks same functions](https://github.com/ividyon/EldenRingHKS)
- SpEffects 133/134 ("Switch Heavy to Heavy Sub" / back) let the TAE swap which heavy comes next. — [c0000.hks L1712–1732](https://github.com/ividyon/EldenRingHKS)
- Chain cancels in the TAE: R1 1 → R1 2 accepted from frame 21 ("LightAttackOnly" from 17). Rolling R1 → next from 21. Running R1 → next from 32. Backstep R1 → 26. GC → 34. Charged R2 → 50. — [frame data bundle](https://github.com/sovietspaceship/elden-ring-frame-data-explorer-data)
- Fextralife: in attack chains "later hits are often faster, and the final hit often deals extra damage". This is consistent with the straight-sword chain MVs 100/101/102/103/**110**, where the 5th hit is +10 % and has double poise (200). — [Fextralife Attacks](https://eldenring.wiki.fextralife.com/Attacks); [ER MV sheet](https://docs.google.com/spreadsheets/d/1j4bpTbsnp5Xsgw9TP2xv6d8R4qk0ErpE9r_5LGIDraU)

### Inferences
- **Routing table for the prototype** (3-hit light chain L1→L2→L3, single heavy H):

| From state | R1 → | R2 → |
|---|---|---|
| Idle / walk / run | L1 | H (charge-capable) |
| Sprint (7 m/s) | Running attack | Running heavy (optional) |
| Sprint-stop skid | L1 (ER: no grace) | H |
| Roll (from cancel point to exit) | Rolling attack | H |
| Backstep | Backstep attack | H |
| Block-stun / perfect guard window | *(ignored)* | Guard counter |
| Running / rolling / backstep attack, guard counter | **L2** | H |
| H (charged or not) | **L2** | H2 (or H again if only one heavy) |
| L1 / L2 | next light | H |
| L3 | L1 | H |
| Any, stamina at 0 | L1 (combo reset) | n/a |

- Routing "context attack → L2" makes each context attack an *opener* that replaces L1 rather than a separate dead-end move. It reuses the existing chain and keeps the action count small. The `ActionRunner` needs only a per-action `next_light` field (default L1; context attacks and heavies → L2).
- With a 3-hit prototype chain, a context attack routed into L2 shortens the remaining chain to L2 → L3. That matches ER's flow (opener plus continuation), and stamina pressure gates the rest.

### Gaps
- The weapon-specific `LightSubStart` types 0–3 (SpEffects 135–138), i.e. which ER weapons route context attacks to something other than light 2, were not enumerated.
- Routing in DS3, Lies of P and Sekiro was not verified from data. DS3 reportedly uses similar HKS logic, but it was not checked.
