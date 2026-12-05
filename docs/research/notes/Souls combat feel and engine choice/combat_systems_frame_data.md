# Souls-like player combat systems and frame data (DS1-3, Elden Ring, Bloodborne, Sekiro, Lies of P)

Scope: the player character only (movement, sword attacks, dodge, block/parry), for tuning a single-player-vs-dummy melee prototype. Researched December 2026.

Frame rate: FromSoftware community frame data is almost always counted at **30 fps (1 frame = 33.3 ms)**, even though PC and modern consoles render at 60. The Elden Ring wiki says it "uses 30 frames per second as a baseline" and that at 60 fps the frame count doubles while the seconds stay the same ([eldenring.wiki.gg – Invincibility Frames](https://eldenring.wiki.gg/wiki/Invincibility_Frames)). The Elden Ring PvP Lexicon says the same: "All data is given in frames at 30 FPS, 1 frame = 33 ms" ([ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)). Sekiro figures are usually given at 60 fps. Every number below states its frame rate where the source does.

---

## 1. Animation commitment: attack phases, cancel windows, input buffer

### Takeaway
FromSoft attacks are fully committed animations. Whether the player can leave an attack early is authored per animation as timed events ("JumpTables") in the TAE animation-event data, not decided by code at runtime. Community data shows light attacks can be cancelled into a dodge roughly 0.1–0.33 s after their active frames end. The input buffer does not seem to be a fixed time: it holds the next input until the current action reaches a cancel point, so a buffered input can fire seconds after the button press.

### Cited findings
**Attack phase model and timings**
- Jerry Zhang's DS3 analysis (on enemy attacks) splits an attack into five phases: Opening Pose, Attack Signal, Attack (hitbox live), End Pose, and Return. Return is the punish window and "generally the longest among the 5 phases." — [Game Developer, "Anatomy of an Enemy Attack in Dark Souls 3"](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)
- Same source: Attack Signal plus Attack "need to have a guaranteed duration of at least 340ms" so a human can react. An End Pose used as bait should last at least 240 ms, or at least 170 ms if Return follows it. Hitboxes are often live for only "2-4 frames" (no fps stated). — [Game Developer](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)
- Same source on input latency: the author measured DS3 input response at about 60–100 ms. Citing Mick West, 50–100 ms feels tight, over 100 ms is noticeable, and about 200 ms feels sluggish. Human reaction is modelled as perceive about 100 ms + think about 70 ms + act about 70 ms. — [Game Developer](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)

**Recovery and cancel windows (Elden Ring, 30 fps)**
- ER PvP Lexicon "Recovery to Dodge / Recovery to Fast WA" (frames after the active frames end before a dodge or a fast Ash of War can come out):
  - Straight Sword 1H R1 1: **8 frames to dodge (0.27 s)**, 6 to fast WA.
  - Heavy Thrusting Sword 1H R1 1: 10 to dodge (0.33 s), 7 to fast WA.
  - A row labelled "1H R1 1 (Sword)": 3 to dodge, 0 to fast WA. The exact weapon is ambiguous in the extract.
  - Jump R1: Heavy Thrusting Sword 2H 6 to dodge, Greatsword 2H 15 to dodge (0.5 s).
  - Fast WAs can be used "on the first frame after the active frames of the attack ended." Slow WAs can be used "on the fifth frame after the active frames have ended."
  - — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)
- Lexicon: blocking can cancel a pivot, the walking state, or an attack's recovery ("block cancelling"). A backswing (the second R1 in a chain) puts the opponent at frame disadvantage because its hitstun "typically lasts longer than the recovery from an attack into the backswing." — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)
- Patch 1.09 increased Elden Ring straight swords' running attack speed, first attack speed, and guard counter speed, and decreased attack recovery time. Frame data from before 1.09 is stale. — [Fextralife ER Straight Sword](https://eldenring.wiki.fextralife.com/Straight+Sword)

**How FromSoft encodes cancels and invulnerability (TAE / JumpTable)**
- A TAE file holds a list of animations, each with a list of "Time Action Events." Each event has a type and a start/end time; TAE files "govern the specific events that occur during animations" (sounds, effects, hitboxes). Only some event types are fully understood. — [Souls Modding – TAE files](https://sites.google.com/view/soulsmods/file-formats/tae-files)
- DS3 JumpTable IDs (community-reverse-engineered):
  - **JT 4**: InvokeAttackAction, "Allow anim cancel during period"
  - **JT 7**: "Prevent rotation during period"
  - **JT 8**: InvokeInvincibilityFrames
  - **JT 24**: unnamed in this source
  - — [DS3 Cinders TAE notes](http://ds3-cinders.wikidot.com/tae-notes)
- Muffin's DS3 moveset guide adds:
  - "Jump Table 5 calls for the window where the animation can be parried."
  - "Jump Table 7 … Prevents turning during an animation."
  - "Jump Table 8 calls for invincibility frames."
  - JT 24 makes the character immune to stagger for its duration (effectively hyperarmor).
  - Jump tables are also used to lengthen or shorten "the pause at the end of an attack."
  - InvokeManualAttackAiming is placed on slow animations to allow aiming while locked on.
  - AddSpEffect_Multiplayer ID 31 adds the "counter frame" effect, which is also listed as "Counter Damage."
  - Combo routing (which attack follows which, roll-into-attack via HKS `Rolling_onUpdate`, charged vs uncharged heavies via SpEffect 100280) lives in HKS (Havok script) plus SpEffects placed in TAE.
  - "2nd Light attacks always repeat after 3rd" by default.
  - — [Muffin's Knowledge Compendium (DS3)](https://soulsmodding.wikidot.com/modding-movesets-the-muffin-knowledge-compenium-ds3)
- Sekiro modding:
  - InvokeAttackAction_Complex is the block that marks "cancel jumptables"; its length sets the window.
  - InvokeAnimCancelEnd_R1 lets an attack cancel the animation during the frames where it is placed.
  - InvokeAttackBehavior adds a hitbox through a BehaviorJudgeId.
  - — [Nexus – Sekiro Modding Basics](https://www.nexusmods.com/sekiro/articles/279) (via search summary; page not fully fetched)
- Sekiro modding wiki: InvokeAttackBehavior[1] "Defines hitboxes"; SetTurnSpeed[224] "Sets the turn rate … while the block is active"; SetMovementMultiplier[760]; AddSpEffect[67]; Blend[16]. — [SekiroResurrection modding wiki – Animations](https://github-wiki-see.page/m/SekiroResurrection/modding-wiki/wiki/Animations)

**Input buffer**
- A DS3 Steam thread disagrees on the buffer length:
  - "very short, maybe 0.3 seconds" in DS1 and Bloodborne, but "In Dark Souls 3 it's 3+ seconds" (Torgo).
  - Another poster says there is no fixed time buffer: "your next input is kept, then triggered at the end of the action," so longer actions buffer longer (Cotcotbracker).
  - Posters report rolls pressed during stagger or Estus firing after the animation ends ("pushed the button 4 seconds ago").
  - No poster states whether the first or last input wins.
  - — [Steam DS3 discussion](https://steamcommunity.com/app/374320/discussions/0/357284131782825962)
- Elden Ring players report a roll pressed before a hit fires after the stagger animation ends, so queued inputs get punished by roll-catches. — [search summary of Steam ER threads](https://steamcommunity.com/app/1245620/discussions/0/3183486320473496446) (anecdotal)
- Lies of P demo analysis:
  - Dodge fires on button release; holding the button runs. Dark Souls also dodges on release.
  - LoP resolves dodge direction when the buffered dodge fires, not when it was pressed, so camera or stick changes during the buffer distort direction. A buffered right dodge produced a second left dodge; a buffered neutral produced a backstep.
  - DS2 fired the buffered direction as intended.
  - A commenter says LoP attacks lock the player in "a little longer" than Soulsborne attacks.
  - — [J. Margaris, "Dodging in the Lies of P demo (kinda)"](https://jmargaris.substack.com/p/dodging-in-the-lies-of-p-demo-kinda)
- Fast Ashes of War are handled differently by the input queue: during a katana jump R2, Spinning Slash can be queued but Double Slash cannot. — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)

### Inferences
- The FromSoft model is roughly: an action is a state with an authored timeline. Event windows (cancel-into-X, i-frames, parryable, stagger-immune, rotation-locked, hitbox-active) switch capabilities on and off. Inputs held in a queue are consumed at the first frame the relevant cancel window opens. Copy this data-driven approach (per-animation tracks of windows) rather than hardcoding timings.
- Because the buffer can hold an input through a whole action, a prototype should cap buffer age. About 0.2–0.3 s, matching the DS1/Bloodborne estimate, is the less frustrating choice. This addresses the DS3 complaint about rolls firing after stagger. Clear the buffer when the player is hit.
- Capture stick direction at press time, in camera space at press time, to avoid the Lies of P buffered-dodge problem.

### Gaps
- No primary or datamined source gave an exact buffer length in frames for any FromSoft game. The figures above are player estimates.
- I found no source confirming a "last input wins" rule. Treat it as a common assumption, not verified fact.
- Startup frames (press to first active frame) for player light and heavy attacks were not found in a fetchable source. The Lexicon tables give recovery, not startup. One unsourced spreadsheet snippet says a 1H dagger attack takes "27 to 28 frames including delay," fps unclear. Unverified.
- I could not fetch the DSAnimStudio TAE template XML, which would give exact event type IDs per game.

---

## 2. Stamina

### Takeaway
DS3 regenerates about 45 stamina/s. Regen pauses during attack animations, is heavily reduced while guarding, and is slower above 70% equip load. An action can start with any positive stamina and drive the bar negative (DS3 floor -60), so the "start with any stamina > 0" rule exists. At zero stamina in Elden Ring the player cannot attack, block, or dodge.

### Cited findings
- DS3:
  - Base regen is about **45 stamina/s** ("Standard rate apears to be 45 stamina/second").
  - Over 70% equip load, regen drops to **37/s**. Under 50% load there is no bonus, unlike DS2.
  - — [Fextralife DS3 Stamina](https://darksouls3.wiki.fextralife.com/Stamina)
- DS3: stamina can go negative: "Negative stamina has a cap of -60." At exactly zero, "Stamina will neither degenerate or regenerate," and negative stamina recovers at the normal rate. Overspending into the negative delays the return to full. Max stamina soft-caps at 160 (40 END). — [Fextralife DS3 Stamina](https://darksouls3.wiki.fextralife.com/Stamina)
- DS3 regen modifiers (per second):
  - Penalties: Greatshield of Glory −20, Toxic −15, Frostbite −15, Impact −10.
  - Boosts: Chloranthy Ring about +7, Green Blossom +5, Power Within +30.
  - Blocking and climbing ladders also reduce regen; the page gives no number.
  - — [Fextralife DS3 Stamina](https://darksouls3.wiki.fextralife.com/Stamina)
- DS1: base regen 45/s. Blocking reduces regen by about 80%. Attacking stops all stamina recovery until the animation finishes. — [darksouls.wikidot.com Stamina](https://darksouls.wikidot.com/stamina) (via search summary)
- Elden Ring:
  - "Running out of stamina will leave the Tarnished unable to attack, cast spells, block or dodge."
  - Regen talismans are small relative to base: Green Turtle Talisman +8/s, Two-Headed Turtle +10/s.
  - Max stamina is 97 at END 11 and 142 at END 40.
  - — [eldenring.wiki.gg Stamina](https://eldenring.wiki.gg/wiki/Stamina)
- Elden Ring block cost: stamina damage taken while guarding = attack's stamina damage × (1 − Guard Boost/100). Examples: dagger (15 Guard Boost) takes 85 of 100; Brass Shield (61) takes 39. — [eldenring.wiki.gg Guard Boost](https://eldenring.wiki.gg/wiki/Guard_Boost)
- Elden Ring sprint drains stamina only in combat. Running out mid-sprint stops the character until stamina recovers. — [search summary incl. Bandai Namco ER combat guide](https://www.bandainamcoent.com/news/elden-ring-introduction-part-4-combat-guide) (secondary; not fetched)
- Nightreign guide: "Guarding will slow down stamina recovery until it is released." — [Game8 Nightreign](https://game8.co/games/Elden-Ring-Nightreign/archives/527124)

### Inferences
- A model consistent with the sources:
  - Stamina is a float.
  - Any action needs stamina > 0 to start and may overdraw to a negative floor.
  - Regen is 0 during attack animations, plus a short delay afterwards.
  - Regen is about 20% of normal while guarding.
  - Guard break triggers when blocked stamina damage exceeds the current pool.

### Gaps
- No sourced per-action costs (roll, backstep, jump, R1/R2, sprint per second) for DS3 or ER were retrieved.
- No sourced length for the post-action regen delay.
- No sourced guard-break stun duration.

---

## 3. Dodge / roll / backstep (i-frames and durations)

### Takeaway
At 30 fps a standard FromSoft roll has i-frames from frame 0 lasting 13–14 frames (~0.43–0.47 s), then about 8 frames (0.27 s) before the next roll is possible. Heavy load roughly doubles recovery. DS1's rolls are 11 i-frames with total length rising from about 24 to 48 frames by load tier. Sekiro's step is much shorter with minimal or disputed i-frames. Lies of P uses a long roll when not locked on and a short hop when locked on.

### Cited findings
- **Elden Ring (30 fps):**
  - Light or medium roll: **14 i-frames**; 17 with Windy Crystal Tear or Crucible Feather Talisman.
  - Heavy roll: **13**; 16 with those items.
  - Jump: 25 i-frames for torso and legs only.
  - Backstep with Crucible talismans: 7–8.
  - Quickstep: 15 (19 vs players). Bloodhound's Step: 16.
  - — [eldenring.wiki.gg Invincibility Frames](https://eldenring.wiki.gg/wiki/Invincibility_Frames)
- **Elden Ring (30 fps), ER PvP Lexicon:**
  - Light roll: 0 startup, 13 i-frames, 8 recovery to roll.
  - Medium roll: 0 / 13 / 8.
  - Heavy roll: 0 / 12 / 16.
  - Bloodhound's Step: 0 / 16 / 9.
  - Windy Tear / Crucible Feather: +3 i-frames and −3 recovery.
  - — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)
  - **Conflict:** the wiki says 14/13 and the Lexicon says 13/12. The one-frame gap is likely counting convention or patch version. The Lexicon extract's column alignment was flagged as slightly ambiguous.
- Elden Ring equip-load thresholds: light <30%, medium 30–70%, heavy 70–100%, overloaded >100% (cannot roll). — [search summary of ER guides](https://screenrant.com/elden-ring-invincibility-iframe-guide/)
- Community testing finds ER medium and light rolls similar in i-frames and stamina; the main difference is speed and distance. — [Screen Rant](https://screenrant.com/elden-ring-invincibility-iframe-guide/) (secondary)
- **DS3 (30 fps):** under 30% load, the roll goes farther with the same total duration and **13 i-frames**; at 30–69.9% it is a normal roll with 13 i-frames. — [Fextralife DS3 Combat/Equip Load](https://darksouls3.wiki.fextralife.com/Equip+Load) (via search summary). Fat roll about 12 i-frames per an unsourced Steam comment. — [Steam DS3](https://steamcommunity.com/app/374320/discussions/0/1733210552690651176)
- DS3 medium roll invincibility "starts on the first frame and lasts 433ms," which equals 13 frames at 30 fps and corroborates the above. — [Game Developer](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)
- **DS1 (30 fps):**
  - Rolls have 11 i-frames in every load tier.
  - Fast roll (≤25% load) totals about 21–24 frames; mid roll (26–50%) 33 frames.
  - Fat roll (51–100%) row: 11 i-frames, 9 recovery, 25 "instability," 3 end recovery, **48 total**.
  - Ninja flip (Dark Wood Grain Ring) has 13 i-frames.
  - — [Dark Souls Wiki (Fandom) – Rolling](https://darksouls.fandom.com/wiki/Rolling) (via search summary; direct fetch blocked)
- **Sekiro (60 fps):**
  - Step is about 18 frames forward and 12 sideways or backwards (community figure).
  - Sources disagree on whether the step has i-frames at all: one guide says none, a Steam user says "extremely small."
  - Grabs are avoided by stepping or jumping, not by deflecting.
  - — [search summary: Steam Sekiro thread](https://steamcommunity.com/app/814380/discussions/0/1850323802574265724), [Twinfinite](https://twinfinite.net/2019/03/sekiro-dodge-how/) (low confidence)
- **Lies of P:**
  - Long roll when not locked on; short hop when locked on. A neutral dodge is a backstep.
  - The author found the i-frames "Generous even." Vulnerability starts as the character stands back up.
  - Dodging into enemies snags on their collision, whereas DS2 slides around them.
  - — [Margaris](https://jmargaris.substack.com/p/dodging-in-the-lies-of-p-demo-kinda)

### Inferences
- Across DS1, DS3, and ER, i-frames are almost constant across load tiers (11 to 14 frames). Load mostly changes recovery, total length, and distance. A prototype's equip-load feel should come from recovery and distance, not i-frame count.
- Typical ER light/medium roll cycle: 13–14 i-frames + 8 recovery ≈ 21–22 frames ≈ **0.70–0.73 s** before the next roll. Heavy: 12–13 + 16 ≈ 0.93–0.97 s.

### Gaps
- No sourced figures for roll distance in metres, roll stamina cost, or non-talisman backstep i-frames in ER or DS3.
- Sekiro step i-frames remain unresolved.

---

## 4. Block, guard break, parry / deflect, posture, guard counter

### Takeaway
Elden Ring parries are short: 4–6 frames of startup then 2–6 active frames at 30 fps (0.07–0.2 s), followed by about 0.5 s of recovery. Sekiro's deflect is 12 frames at 60 fps (0.2 s) and shrinks when the button is spammed. Lies of P's perfect guard is reportedly about 9 frames, generally read as tighter than Sekiro. Guarding is a "soft" defence: it costs stamina in ER, posture in Sekiro, and recoverable HP in Lies of P.

### Cited findings
- **ER parry frames (30 fps), ER PvP Lexicon** (startup / parry frames / recovery to roll / recovery to AoW):
  - Golden Parry: 4/6/15/16
  - Buckler: 4/5/16/18
  - Dagger: 6/4/15/16
  - Medium shield, thrusting sword, claw (off-hand): 6/2/17/18
  - — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)
- **ER Buckler Parry (wiki.gg):**
  - The parry window is "active for 5 frames/0.17 seconds, from frame 5/0.17 seconds in until frame 10/0.33 seconds in."
  - Guard is active for the first 11 frames. The skill ends after 21 frames (0.70 s).
  - Buckler Parry is 4 frames shorter than other parry skills.
  - Patch 1.12 let other actions start 3 frames earlier.
  - — [eldenring.wiki.gg Buckler Parry](https://eldenring.wiki.gg/wiki/Buckler_Parry)
- Parrying Dagger: 4 startup, 4 active, 17 recovery at 30 fps. The wiki notes a conflict with 15 recovery on another page. — [Fextralife Parrying Dagger (via search)](https://eldenring.wiki.fextralife.com/Parrying+Dagger)
- **Riposte:** after a parry or guard break, R1 becomes a riposte. Lexicon motion values: dagger 440–520, straight sword 330, spear 280. — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)
- **ER guard counter:** press Strong Attack "Immediately after guarding an incoming attack." It is "much faster than typical strong attacks" and deals stance damage "comparable to a fully-charged strong attack." The player is vulnerable during it. No frame window is listed. — [Fextralife ER Guard Counter](https://eldenring.wiki.fextralife.com/Guard+Counter)
- **Sekiro deflect (60 fps):**
  - "12 frames by default (0.2 seconds before the attack hits)."
  - Each recent press shrinks the window, "to as little as 4 frames, even 0 frames if you spam it too fast."
  - The penalty clears after 30 frames, or immediately after a successful deflect.
  - Pressing too early results in a normal guard.
  - Several deflects in a short time raise the posture damage dealt per deflect.
  - — [Fextralife Sekiro Deflection](https://sekiroshadowsdietwice.wiki.fextralife.com/Deflection)
  - An earlier search snippet attributed "30 frames default, 7 frames if Guard recently released" to the same wiki. The fetched page says 12/4/0, so the snippet is probably stale or misread.
  - One secondary article cites a "2023 DSAnimStudio analysis" with the deflect window at frames 1–12 and guard at frames 13–36 at 60 fps. — [itechguides (via search)](https://www.itechguides.com/master-parry-timing-and-perfect-dodges-in-soulslike-games/) (low confidence; consistent with 12 f)
- **Sekiro posture:** both the player and enemies have posture. Recovery is faster at higher Vitality (HP%) and faster while holding guard. A perfect deflect damages enemy posture; an imperfect guard costs the player posture. — [Fextralife Sekiro basics](https://fextralife.com/sekiro-the-basics-novice-guide-tips-and-tricks/), [Fandom Sekiro](https://sekiro-shadows-die-twice.fandom.com/wiki/Unseen_Aid) (no numeric rates found)
- **Lies of P perfect guard:**
  - A Nexus mod raises the perfect guard window "from 9.3 frames to 15 frames" (a lighter version uses 12). Mirror page; fps unstated, likely 60, which gives about 0.155 s.
  - Players describe it as tighter than Sekiro's deflect.
  - — [Nexus LoP mod 161 (mirror)](https://gamecytus.netlify.app/host-https-www.nexusmods.com/liesofp/mods/161), [PiunikaWeb](https://piunikaweb.com/blog/lies-of-p-player-lament-over-the-tight-parry-window-ruining-combat)
- **Lies of P guard regain:**
  - A normal guard loses HP, which becomes "Guard Regain" (gray HP) recoverable by attacking before it decays.
  - A perfect guard takes no HP damage and gives no regain state.
  - Perfect guards build enemy Groggy (opens a Fatal Attack), damage enemy weapons, and are how Fury attacks are countered.
  - — [Samurai Gamers](https://samurai-gamers.com/lies-of-p/guard-regain-guide/), [Escapist](https://www.escapistmagazine.com/how-to-perfect-guard-in-lies-of-p/), [Ginx](https://ginx.tv/en/lies-of-p/guard-system)
- **Bloodborne rally:** lost HP can be regained by hitting back. The decay begins about 2.5 s after the hit (community estimate). Visceral attacks regain the full amount within the window. Firearms do not regain. — [Fextralife Bloodborne Regain](https://bloodborne.wiki.fextralife.com/Regain) and search-summary sources

### Inferences
- Parry design pattern across ER: short startup (0.13–0.2 s) before a 0.07–0.2 s active window, then 0.5 s+ of recovery. Whiffing is expensive.
- Sekiro and Lies of P instead make the defensive button low-risk on a miss: it falls back to a guard. They punish spam with a shrinking window (Sekiro) or chip and regain-HP costs (LoP).
- For a vs-dummy prototype, the Sekiro "guard with an early deflect window" model is the cheapest to build and tune: one button, two timings.

### Gaps
- No sourced guard-break stun duration, ER guard counter input window, or Sekiro posture regen rate per second.
- The Lies of P figure is from a mod description on a mirror page, not datamined from the base game by a verified source.
- DS3 per-shield parry frames appeared only in an unverified 2017 forum summary (buckler about 12 frames, small shields about 10, medium about 6) and are not reported as fact.

---

## 5. Poise, hyperarmor, stagger (player side)

### Takeaway
ER poise is a hidden "poise HP" bar that refills after a stagger. Hyperarmor temporarily adds poise during specific heavy-weapon attack frames, authored as an animation event (DS3 JT 24). Player hitstun ranges from about 0.33 s (light stagger) to about 3 s (knockdown) before the player can roll again.

### Cited findings
- ER poise works as an invisible poise HP bar. At 0 you stagger and it resets to max. Enemy attacks typically deal 50, 100, or much more poise damage, so the breakpoints at 51 and 101 matter. — [GameSkinny](https://www.gameskinny.com/tips/elden-ring-poise-explained/) (secondary)
- Hyperarmor gives extra poise during certain attacks and "restores some of your Poise Health."
  - It applies on two-handed greatswords, curved greatswords, great katanas, greataxes, hammers, great hammers, and great spears, and on colossal weapons generally.
  - The Mace has it on 1H heavy and charged attacks. Ghiza's Wheel has it while holding a charge.
  - Since 1.10, hyperarmor adds PvP-only damage negation: 0% / 7.5% / 17.5% / 40–50% by tier.
  - Super Armor (often on airborne attacks) gives effectively unlimited poise.
  - Reaper 2H attacks ignore Damage Level 1 and 8 staggers.
  - — [eldenring.wiki.gg Hyper Armor](https://eldenring.wiki.gg/wiki/Hyperarmor)
- DS3 TAE JumpTable 24 grants stagger immunity for its duration. — [Muffin's Compendium](https://soulsmodding.wikidot.com/modding-movesets-the-muffin-knowledge-compenium-ds3)
- **ER hitstun on the player (30 fps)**, frames until roll / frames until Ash of War:
  - Damage Level 1 (short stagger): 10/7 (0.33 s)
  - Level 2 (moderate): 25/24 (0.83 s)
  - Level 3 (long): 35/30 (1.17 s)
  - Level 6 (faceplant): 54/59 (1.8 s)
  - Level 7 (knockdown): 93/93 (3.1 s)
  - "After the fourth hit, you are able to instantly roll out of any hitstun animation," a built-in anti-infinite-combo rule.
  - — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)
- Irregular Poise Event: occasionally an attack that should poise-break produces no flinch, for example on headshots, while turning, or while crouching. — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)

### Inferences
- For a prototype: give heavy and charged attacks a hyperarmor window from late startup through the active frames, as a poise bonus rather than full immunity. Use about 3 hitstun tiers (0.33 / 0.8 / 1.2 s). Allow a dodge-out after N consecutive hits.

### Gaps
- No sourced numbers for the hyperarmor poise multiplier, its exact frame placement, or the poise-HP regen delay.

---

## 6. Attack types (light / heavy / charged / running / rolling / backstep / jump)

### Takeaway
The core FromSoft set is light (R1) chains, heavy (R2) with charge, running attack, rolling and backstep attack, jump attack, guard counter (ER), and riposte/backstab. In the engine most are just "which attack animation an input maps to from which state," routed through HKS combo logic.

### Cited findings
- DS3 combo routing is in HKS scripts: the "2nd Light attacks always repeat after 3rd" default; `Rolling_onUpdate` "changes the attacks a roll combos into"; charged and uncharged heavies are controlled by SpEffect 100280 placed in TAE. — [Muffin's Compendium](https://soulsmodding.wikidot.com/modding-movesets-the-muffin-knowledge-compenium-ds3)
- Elden Ring's frame tables list 1H R1 1 through 1H Jumping, with 2H variants, as separate moves. Jump R1s have their own recovery values; e.g. Greatsword 2H JR1 has 15 recovery to dodge. Neutral jumps have "very good tracking" from walking but "no tracking whatsoever when used during a recovery." — [ER PvP Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic)
- Guard counter is a distinct fast heavy, available right after a successful block. — [Fextralife ER Guard Counter](https://eldenring.wiki.fextralife.com/Guard+Counter)
- Patch 1.09 tuned straight sword running attack, first attack, and guard counter speed separately. These are independently tuned animations. — [Fextralife ER Straight Sword](https://eldenring.wiki.fextralife.com/Straight+Sword)

### Inferences
- **Core** for a sword prototype: a 3-hit light chain (looping 2→3 like DS3), a heavy with an optional charge, a roll attack, and a running attack.
- **Optional:** backstep attack, jump attack, guard counter, riposte. All reuse the same state-to-animation routing.

### Gaps
- No designer interview or GDC talk explicitly ranking which attack types are essential was found.

---

## 7. Hit detection, tracking, and lock-on

### Takeaway
FromSoft weapon hitboxes are defined between "dummy poly" points on the weapon model and switched on by InvokeAttackBehavior TAE events. Hitboxes are notably larger than the weapon mesh. Turning during attacks is allowed until a TAE rotation-lock event (JT 7) disables it, which gives the "tracks during startup, committed after" feel.

### Cited findings
- Weapon hit definitions use "Hit X Dummy Poly [1]" as the start and "[2]" as the end of the box. Dummy polys are 3D points placed in the weapon model. Hit 0 is the damage hitbox; Hit 1 is the collision box ("what makes you bounce off"). The BehaviorJudgeId field in AttackBehavior events can be edited in DSAnimStudio or Smithbox. — [Modding hitbox doc (Google Doc)](https://docs.google.com/document/d/1Dzb_aiG7K3rmQQVleemFK2swlu0wt8Ef3hlHOkenyng/export?format=pdf) (via search summary)
- Overlapping InvokeAttackBehavior events need distinct `unk04` indices, and they fire only when a SpEffect's StateInfo matches. — [Muffin's Compendium](https://soulsmodding.wikidot.com/modding-movesets-the-muffin-knowledge-compenium-ds3)
- DS3 weapon hitboxes are often "several times the size of the weapon model." — [search summary (TVTropes-style analysis)](https://TVTropes.org/pmwiki/pmwiki.php/Main/HitboxDissonance); Zhang likewise says enemy hitboxes are enlarged for power fantasy. — [Game Developer](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)
- Rotation and tracking controls:
  - JT 7 "Prevent rotation during period." — [Cinders](http://ds3-cinders.wikidot.com/tae-notes)
  - InvokeManualAttackAiming allows aiming during slow attacks while locked on. — [Muffin](https://soulsmodding.wikidot.com/modding-movesets-the-muffin-knowledge-compenium-ds3)
  - SetTurnSpeed[224] sets the turn rate while active. — [Sekiro modding wiki](https://github-wiki-see.page/m/SekiroResurrection/modding-wiki/wiki/Animations)
- Lies of P lock-on changes the dodge from a long roll to a short hop. Holding toward a locked-on enemy while dodging makes the player drift sideways with each dodge. — [Margaris](https://jmargaris.substack.com/p/dodging-in-the-lies-of-p-demo-kinda)

### Inferences
- Implement attacks as swept volumes between two weapon-space points (base and tip), sampled each frame and swept between the previous and current frame. Keep a per-swing "already hit" set so each target is hit once per swing. This matches the dummy-poly start/end structure, but how FromSoft interpolates between frames is not documented.
- Allow full turn speed during early startup, reduce it through late startup, and lock rotation from the active frames onward. Lock-on should snap facing toward the target at attack start.

### Gaps
- No source documents FromSoft's between-frame sweep or interpolation, or a "one hit per swing" rule. These are standard practice, not verified.
- No numeric turn rates (deg/s) for player attacks or lock-on strafing were found.

---

## 8. Healing commitment (Estus / Flask)

### Takeaway
Healing is a rooted, committed animation where the heal lands partway through. Elden Ring AI is scripted to punish the visible start of the drink, which makes healing a deliberate risk decision.

### Cited findings
- Elden Ring bosses react to the start of the healing animation, not the button press. — [Mein-MMO](https://mein-mmo.de/en/elden-ring-one-of-the-most-unfair-mechanics-in-the-game-works-differently-than-you-thought,1103223); [PC Gamer dataminer article](https://www.pcgamer.com/elden-ring-dataminer-explains-why-enemies-smack-you-when-you-reach-for-a-potion) (body not retrievable)
- Committing to the drink means an incoming hit can land before the heal finishes. — [PC Gamer (via search)](https://www.pcgamer.com/elden-ring-dataminer-explains-why-enemies-smack-you-when-you-reach-for-a-potion)
- In DS3, a roll buffered during Estus fires after the drink ends. — [Steam DS3](https://steamcommunity.com/app/374320/discussions/0/357284131782825962)

### Gaps
- No sourced frame counts for flask duration or heal-application time were found.

---

## 9. Designer and dataminer resources

### Cited findings
- **TAE editing tools:** DSAnimStudio (Meowmaritus), Smithbox TAE editor, TAE-DX, TaeVessel, MeowTAE. — [Souls Modding TAE](https://sites.google.com/view/soulsmods/file-formats/tae-files), [DSAnimStudio releases](https://github.com/Meowmaritus/DSAnimStudio/releases?page=5), [Nexus TAE-DX](https://www.nexusmods.com/darksouls/mods/1519)
- **Jump table and HKS references:** Cinders TAE notes; Muffin's DS3 Compendium; Souls Modding wiki TAE format page. — [Cinders](http://ds3-cinders.wikidot.com/tae-notes), [Muffin](https://soulsmodding.wikidot.com/modding-movesets-the-muffin-knowledge-compenium-ds3), [soulsmodding.com TAE](https://www.soulsmodding.com/doku.php?id=format%3Atae)
- **Frame data:** ER PvP Lexicon (30 fps tables for rolls, parries, recovery, hitstun) and the eldenring.wiki.gg i-frame tables. — [Lexicon](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic), [wiki.gg](https://eldenring.wiki.gg/wiki/Invincibility_Frames)
- **Design analysis:** Jerry Zhang, "Anatomy of an Enemy Attack in Dark Souls 3." — [Game Developer](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)

### Gaps
- No FromSoftware or Neowiz GDC talk with player-side frame numbers was found.

---

## 10. Tuning starting points for a prototype

All values are in seconds and are derived from the 30 fps data above (frame × 0.0333). Rows marked † are inferred, not taken directly from a source.

| Parameter | Default | Derived from |
|---|---|---|
| **Roll** | | |
| Roll startup to first i-frame | 0.0 | ER Lexicon: rolls have 0 startup |
| Roll i-frames | 0.43 (13 f) | DS3 433 ms; ER 13–14 f |
| Roll recovery before next roll (light) | 0.27 (8 f) | ER Lexicon |
| Roll recovery before next roll (heavy) | 0.53 (16 f) | ER Lexicon |
| Roll total cycle, light | ~0.70 | 13 + 8 f |
| Backstep i-frames † | 0.15–0.25 | ER talisman backstep 7–8 f |
| Backstep total † | ~0.5 | |
| **Light attack** | | |
| Startup (press to hitbox) † | 0.30–0.35 | Zhang's 340 ms readable minimum, applied loosely |
| Active frames | 0.07–0.13 (2–4 f) | Zhang |
| Recovery before dodge-cancel | 0.27 (8 f) | ER straight sword R1 |
| Total light attack † | 0.8–1.0 | |
| Chain window (next R1 accepted) † | Open from about the end of active frames until recovery ends | |
| Heavy/charged attack | Startup 1.5–2× light; hyperarmor from mid-startup through active; recovery before dodge 0.33–0.5 (10–15 f) | ER heavy and jump R1 recovery 10–15 f |
| **Input** | | |
| Input buffer max age † | 0.25 | 0.3 s DS1/BB estimate; avoid DS3-style seconds-long buffers |
| Buffer clearing † | Clear on hit; capture direction at press time | |
| **Parry (ER style)** | | |
| Parry startup | 0.13 (4 f) | ER parry data |
| Parry active | 0.17 (5 f) | ER parry data |
| Parry recovery | 0.53 (16 f) | ER parry data |
| Parry total | ~0.7 | ER parry data |
| **Deflect (Sekiro style)** | | |
| Deflect window | 0.20 from guard press | |
| Spam floor | 0.067 | |
| Spam penalty reset | 0.5 | |
| **Perfect guard (Lies of P style)** | | |
| Window | ~0.15 | |
| Guard-regain decay † | Delay about 2.5 s, then drain | Bloodborne rally ~2.5 s |
| **Stamina** | | |
| Max | 100 | |
| Regen | 45/s | DS1/DS3 |
| Regen while guarding | ~9/s (×0.2) | DS1: −80% |
| Regen during attacks | 0 | DS1 |
| Regen delay after action † | 0.3–0.5 | |
| Action gate | Allow any action at stamina > 0; floor about −60% of max | DS3 −60 cap |
| Roll cost † | 15–20 | |
| Light attack cost † | 12–20 | |
| Heavy attack cost † | 25–35 | |
| Sprint cost † | 10/s | |
| Block cost | Incoming stamina damage × (1 − guardBoost) | ER formula |
| Guard break † | When block cost exceeds current stamina; stun 1.0–1.2 s, riposte-able | |
| **Player hitstun** | | |
| Light | 0.33 | ER Damage Level 1 |
| Medium | 0.83 | ER Damage Level 2 |
| Heavy | 1.17 | ER Damage Level 3 |
| Knockdown | 3.1 | ER Damage Level 7 |
| Combo-escape rule | Allow roll-out after the 4th consecutive hit | |
| **Turning** | | |
| Turn rate and lock † | Full turn rate in the first ~50% of startup, then lock rotation through active and recovery | JT 7 pattern |
| Lock-on facing † | Snap toward target at attack start | |
| **Healing** | | |
| Heal (Estus-like) † | ~1.5–2.0 total; HP applied at ~0.8–1.0; rooted, walk-speed only; not cancellable before the heal applies | No sourced frame data |

Engine note: author all windows (hitbox, i-frames, cancel-to-roll, cancel-to-attack, parry-active, hyperarmor, rotation-lock) as timed event tracks per animation, following FromSoft's TAE/JumpTable approach. Tuning then means sliding windows rather than editing code.
