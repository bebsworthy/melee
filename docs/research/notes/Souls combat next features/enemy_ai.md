# Souls-like basic melee enemy ("hollow soldier") — design rules, numbers and AI implementation

Scope: one human-sized sword enemy for the Godot 4.7 prototype, which already has a TrainingDummy (timer swings, light/heavy wind-ups 0.46/0.53 s, flinch/knockdown/death/get-up, staggered by a perfect-guard deflect) and a player with lock-on, roll, guard and heal. Research date 2026-12-05. Numbers marked **(uncertain)** are inferred or come from secondary sources only.

Source-quality notes up front:
- The best primary-ish material on FromSoftware's AI internals is (a) the Paramdex `NpcThinkParam` definition (field names and Japanese/English descriptions from the game's param schema), (b) the ElaDiDu "readable-ds-lua" ERAiAPI reference (C++ functions exposed to the Lua AI), and (c) the nega.tv "Low-Tech AI of Elden Ring" write-up (2026-06-23), which **rewrites the decompiled Lua as simplified pseudo-code** — its numbers are illustrative of the structure, not verbatim game values, and its author says the real Lua "doesn't work exactly this way".
- I found **no** primary source giving concrete per-enemy NpcThinkParam values (e.g. a Hollow Soldier's `eye_dist`), and no verbatim vanilla `GOAL_COMMON_*` script excerpt. Those are listed as gaps.
- Token systems: only secondary write-ups of the id Software GDC talks (Tommy Thompson on Game Developer); the GDC Vault video itself is paywalled.

---

## 1. Perception and aggro (sight cone, distances, hearing, aggro on hit, leash, return home)

### Takeaway
FromSoftware drives perception from a per-enemy `NpcThinkParam` row: separate sight cones (normal, "search", and in-battle override) given as range + horizontal/vertical angle, a hearing radius with a near "cut" distance, smell, forget timers, and three leash distances (`backhomeDist`, `backhomeBattleDist`, `maxBackhomeDist`) feeding a `BackToHome` goal. Being hit by an attacker the AI is not tracking fires its own interrupt (`Damaged_Stranger`), i.e. aggro-on-hit is built in. Copy this data layout into an `EnemyPerceptionData` resource.

### Cited Findings
- `NpcThinkParam` (Elden Ring) perception fields: `eye_dist` (sight range, m), `eye_angX` / `eye_angY` (sight angle height/width, deg, max 180), `eye_BackOffsetDist` (cone starts this far *behind* the character's center), `eye_BeginDist` (targets closer than this to the cone origin are not detected), separate `searchEye_dist/angX/angY` (search-state sight) and `battleEye_updateDist/AngX/AngY` (in-battle sight override) — [Paramdex NpcThinkParam.xml](https://github.com/soulsmods/Paramdex/blob/master/ER/Defs/NpcThinkParam.xml)
- Hearing/smell: `ear_dist` (hearing range, m), `ear_listenLevel` (sensitivity, default/max 128), `ear_soundcut_dist` (sounds closer than this are not heard), `nose_dist` (smell range, m); `disableDark` toggles whether darkness shrinks caution sight range and battle start distance — [Paramdex NpcThinkParam.xml](https://github.com/soulsmods/Paramdex/blob/master/ER/Defs/NpcThinkParam.xml)
- Memory/forget timers with defaults: `SightTargetForgetTime` 600 s, `SoundTargetForgetTime` 3 s, `searchTargetLv1ForgetTime` 5 s, `searchTargetLv2ForgetTime` 8 s; escalation thresholds `searchThreshold_Lv0toLv1` 10, `searchThreshold_Lv1toLv2` 70 (i.e. a graded suspicion meter: normal → caution → search Lv1 → search Lv2 → battle) — [Paramdex NpcThinkParam.xml](https://github.com/soulsmods/Paramdex/blob/master/ER/Defs/NpcThinkParam.xml)
- Per-state goal hooks: `goalAction_ToCaution`, `goalAction_ToCautionImportant` (important sound), `goalAction_ToSearchLv1`, `goalAction_ToSearchLv2`, `goalAction_ToDisappear` (target lost → memory target), `changeStateAction_ToNormal`, plus `callHelp_ReplyBehaviorType` for answering an ally's call for help — [Paramdex NpcThinkParam.xml](https://github.com/soulsmods/Paramdex/blob/master/ER/Defs/NpcThinkParam.xml)
- Leash fields: `maxBackhomeDist` = distance at which the NPC returns home "regardless of circumstances"; `backhomeDist` = distance for returning home while still fighting; `backhomeBattleDist` = distance at which it gives up returning home and fights instead; `nonBattleActLife` = seconds of non-battle behaviour while aware of an enemy; `BattleStartDist` (m) — all passed to `COMMON_SetBattleActLogic` — [Paramdex NpcThinkParam.xml](https://github.com/soulsmods/Paramdex/blob/master/ER/Defs/NpcThinkParam.xml)
- Return-home details: `BackHome_LookTargetTime` default 3 s and `BackHome_LookTargetDist` default 10 m (it keeps looking at the player while walking home if the player is within 10 m); `BackHomeLife_OnHitEneWal` default 5 s (BackToHome goal lifetime after touching a blocking "enemy wall"); `backToHomeStuckAct`, `actTypeOnFailedPath` (fallback when pathfinding fails or home limit reached) — [Paramdex NpcThinkParam.xml](https://github.com/soulsmods/Paramdex/blob/master/ER/Defs/NpcThinkParam.xml)
- Interrupts relevant to aggro: `INTERUPT_Damaged`, `INTERUPT_Damaged_Stranger` (hit by an attacker not in the AI's targeting system), `INTERUPT_FindEnemy`, `INTERUPT_LookedTarget`; `TeamHelp_*` functions for calling/answering allies — [readable-ds-lua ERAiAPI AiFunc](https://eladidu.github.io/readable-ds-lua/d1/d81/class_ai_func.html)
- General melee-game practice: "enemies usually try to follow the player when the player tries to leave the fight," until an obstacle or the edge of their patrol area — [Bart Vossen, Game Developer 2015](https://gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems)

### Inferences
- Implement perception as: sight cone check (distance ≤ `eye_dist`, |yaw| ≤ `eye_angY`/2, |pitch| ≤ `eye_angX`/2, plus a raycast LOS on the physics layer) + hearing sphere for player noise events (sprint footsteps, roll landing, attack swings, heal) + an "always notice" proximity radius. The `eye_BackOffsetDist` trick (cone apex behind the body) cheaply gives a small rear awareness without a 360° check.
- Suggested starting values for a hollow soldier **(uncertain — no sourced vanilla values)**: sight 18–20 m, cone 100–120° wide / 60° tall, in-battle sight 30 m / 180°; hearing 8 m for sprint/roll, 4 m for walking; always-notice radius 2 m; suspicion meter rising ~2/s in cone at range, instantly to battle under 6 m or on hit.
- Leash **(uncertain)**: `backhomeDist` ≈ 25 m from home (start walking home if the player is out of reach), `maxBackhomeDist` ≈ 40 m (always go home), `backhomeBattleDist` ≈ 6 m (if the player re-engages this close on the way home, fight). Walk home facing the path but snap-look at the player when within 10 m for up to 3 s (mirrors the ER defaults). Fully reset HP only when home and out of battle (DS-style enemies do not regen while walking home — unverified).
- Aggro on hit: any damage from the player puts the enemy straight into battle regardless of cone (map `Damaged_Stranger`).
- Forget: lose sight → keep "last known position" for ~5–8 s (ER search Lv1/2 defaults), walk there, look around, then return home.

### Gaps
- No sourced per-enemy values for `eye_dist`, `ear_dist`, `backhomeDist`, etc. for any DS/ER soldier-type enemy; they live in regulation.bin and community param spreadsheets I did not retrieve. Running Smithbox/DSMapStudio on game data would give them.
- Whether enemies regenerate HP while leashing home in DS1/DS3/ER was not verified.

---

## 2. Spacing, strafing, approach, backing off, and how many attack at once

### Takeaway
FromSoftware's AI quantises distance into bands (engine helper: Near 3 m, Middle 6 m, Far 15 m, Out 999 m) and after an attack runs an "adjust space" step (sidestep / back off / approach) before the next decision. In multi-enemy design the standard tool is an attack-token or "kung-fu circle" system: only token holders attack; others strafe, reposition and look busy. Industry average is one attack every 2–3 s per player.

### Cited Findings
- `GetDistParam` converts named distance bands: Near = 3, Middle = 6, Far = 15, Out = 999 (m) — [readable-ds-lua ERAiAPI AiFunc](https://eladidu.github.io/readable-ds-lua/d1/d81/class_ai_func.html)
- Decompiled FromSoftware goal tables contain `Initialize`, `Activate`, `Act00..Act99`, `Interrupt`, `ActAfter_AdjustSpace`, `Update`, `Terminate` callbacks; `ActAfter_AdjustSpace` runs after an act (name implies spacing adjustment; page doesn't describe its logic) — [Sekiro wiki (biligame), LuaDecompiler](https://wiki.biligame.com/sekiro/LuaDecompiler)
- `TurnTo` / `SetTurnReferenceDirection` set the facing target, which "sideways movement uses to know when to stop" — [readable-ds-lua ERAiAPI AiFunc](https://eladidu.github.io/readable-ds-lua/d1/d81/class_ai_func.html)
- "In most of the games I looked at, an enemy attacks the player every two-to-three seconds on average"; enemies do not attack simultaneously or shortly after one another; generally hold off while the player is staggered — [Bart Vossen, Game Developer 2015](https://gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems)
- Near/far grouping: only near-group enemies melee; DmC keeps a no-go zone around the player; Aztez has each enemy type keep its own set distance; enemies try to be on-screen before attacking and almost never attack off-screen — [Bart Vossen, Game Developer 2015](https://gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems)
- DOOM (2016): each attack type has a limited token count; a demon must acquire a token before attacking and release it after; token counts scale with difficulty; demons can steal tokens if better positioned (no numbers published in the write-up) — [Tommy Thompson, Game Developer 2018](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-) (secondary summary of the GDC 2017/2018 id talks; [GDC Vault entry](https://gdcvault.com/play/1024186/Bringing-Hell-to-Life-AI) paywalled). DOOM also forbids starting a new attack until the current one completes when the player can't respond — same source.
- Kung-fu circle originated in Kingdoms of Amalur: Reckoning; a stage manager grants approach and attack slots based on enemy weights and attack weights; waiting enemies stay outside the circle until allowed — [Unity 2018 AI Cookbook (O'Reilly)](https://www.oreilly.com/library/view/unity-2018-artificial/9781788626170/d9807718-33bb-41f9-884e-59caf70dc0ac.xhtml); [Battle Circle AI (Tuts+)](https://code.tutsplus.com/battle-circle-ai-let-your-player-feel-like-theyre-fighting-lots-of-enemies--gamedev-13535t)
- Secondary: non-token enemies "strafe, advance, reposition" which is what makes the fight look alive; Naughty Dog described the same idea for melee in TLOU2 — [StraySpark blog](https://www.strayspark.studio/blog/attack-token-system-ue5-group-combat-that-feels-fair) (secondary, unverified)

### Inferences
- Bands for a sword hollow (sword reach ~1.8–2.2 m) **(uncertain)**: Close < 2.0 m (in reach of a light swing), Mid 2.0–4.5 m (in reach of a lunging/heavy step-in), Far 4.5–12 m (approach), Out > 12 m (run/chase with NavigationAgent3D).
- Waiting behaviour: when no attack is chosen (cooldowns, no token, or a "watch" roll), strafe sideways around the player for 1–2.5 s at walk speed (~1.2–1.6 m/s), holding 3–4 m, always facing the player; flip direction on wall contact or randomly. After every attack, run an `AdjustSpace` step: 40% short backstep/back-walk 1–1.5 m, 30% sidestep, 30% none (re-decide immediately) **(uncertain, tuning)**.
- Approach: walk (~1.5 m/s) inside Far, run (~4 m/s) beyond, slowing in the last 1 m so the enemy isn't sliding into its attack range.
- For the single-enemy prototype, still add a trivial `AttackTokens` autoload (max 1 melee token, 0.6–1.0 s re-grant cooldown) so a second enemy later doesn't need a refactor.

### Gaps
- No primary source for FromSoftware's typical strafe durations or what `ActAfter_AdjustSpace` does in vanilla scripts (would need a decompiled script dump).
- No published token counts for DOOM per difficulty.

---

## 3. Attack selection (distance/angle weighted choice, cooldowns, combos, delays, punishing heals/whiffs, FromSoftware goals)

### Takeaway
FromSoftware's structure is a pushdown "goal stack": a top-level battle goal, each think step computes a weight per act from distance band (and HP, angle, cooldowns), does a weighted-random pick, and pushes a queue of sub-goals (e.g. ApproachTarget then Attack(combo stages)). Interrupts (damage, item use, guard events, target attacking) can clear the queue and push a reaction. Heal punishing is an interrupt on the player's item-use animation gated by a probability roll.

### Cited Findings
- Goals are "a unique state that the AI can be in", parameterisable, "really just an immutable table of functions"; a stack makes it a pushdown automaton; each frame the top goal updates and returns Continue / Success / Failure; Success/Failure pop, Failure also pops unexecuted siblings up to the parent — [nega.tv, The Low-Tech AI of Elden Ring (2026)](https://nega.tv/posts/low-tech-ai-of-elden-ring.html)
- Illustrative selection (author's pseudo-code, not verbatim game values): `ApproachTarget` pushed when target_distance > 2.0; weight tables per band, e.g. Far (> 6.0) `[15, 65, 0, 10, 10]`, Mid (> 1.5) `[0, 0, 5, 60, 35]`, Close `[0, 0, 20, 40, 40]` over [death ray, leap, ground slam, light combo, heavy combo]; `common::battle_activate` does weighted-random selection; light combo gets an extra repeat if `fate < 0.2`; cooldown helpers zero a weight if the same anim was used within 8 s / 10 s — [nega.tv](https://nega.tv/posts/low-tech-ai-of-elden-ring.html)
- Illustrative interrupts: on `UseItem`, if `fate < 0.5` clear sub-goals and do a light combo; on damage from below at < 1.0 m with `fate < 0.8`, ground slam; Bell Bearing Hunter has an 85% chance to abort and attack when the player casts or uses an item; goals have lifetimes (s) to break out of stuck states; actor keeps a float blackboard reset in `Initialise` — [nega.tv](https://nega.tv/posts/low-tech-ai-of-elden-ring.html)
- Engine API: `AddTopGoal` (subgoal with lifetime + up to 10 params), `HasGoal`, `IsActiveGoal`, `Replaning`; `AddNPCActProb`/`GetNPCActProb`/`ResetNPCActProb` (act probabilities from `NpcAiBehaviorProbability` params); `Common_Battle_Activate` in `common_battle_func.lua`; `DbgGetForceActIdx` forces an act for debugging — [readable-ds-lua ERAiAPI AiFunc](https://eladidu.github.io/readable-ds-lua/d1/d81/class_ai_func.html)
- Interrupt list: `INTERUPT_UseItem` (target used an item; triggered from the player's HKS `act(143, 1)`), `INTERUPT_FindAttack` (target attacked; `act(143, 0)`), `INTERUPT_MissSwing` (target missed a swing — noted as DS1-only), `INTERUPT_GuardBegin/GuardFinish/GuardBreak` (target guard state), `INTERUPT_SuccessGuard`, `INTERUPT_AIGuardBroken`, `INTERUPT_AIReboundByOpponentGuard`, `INTERUPT_UnfavorableAttack`, `INTERUPT_Shoot`; observer regions (`AddObserveArea`, etc.) fire inside/outside interrupts — [readable-ds-lua ERAiAPI AiFunc](https://eladidu.github.io/readable-ds-lua/d1/d81/class_ai_func.html)
- "Input reading" for heals: per Zullie the Witch's analysis as reported, the AI watches the player's in-game *animation* (state flags set by the player's behaviour script), not button presses; Zullie admits "some amount of conjecture" — [GamesRadar](https://gamesradar.com/heres-why-elden-ring-enemies-stab-you-every-time-you-try-to-heal); [PC Gamer](https://www.pcgamer.com/elden-ring-dataminer-explains-why-enemies-smack-you-when-you-reach-for-a-potion) (body not retrievable; headline only). Consistent with the HKS `act(143, 1)` hook above.
- Players' fairness complaint: the AI "should never do anything that can't technically be responded to" — forum opinion summarised in the same search (opinion, not design rule).
- Variety in general melee games: context-driven decision tree with "some randomness" so stronger attacks are rarer; Ninja Gaiden 2 grabs blocking players — [Bart Vossen, Game Developer 2015](https://gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems)

### Inferences
- Hollow-soldier act table (weights per band; `0` = unavailable) **(uncertain — tuning starting point)**:
  | Act | Close <2 m | Mid 2–4.5 m | Far 4.5–12 m | Cooldown |
  |---|---|---|---|---|
  | Light slash (1-hit) | 40 | 10 | 0 | 0 s |
  | Light 2-hit combo (30% chance of 3rd hit) | 30 | 0 | 0 | 4 s |
  | Heavy overhead (hyperarmor) | 15 | 25 | 0 | 6 s |
  | Lunge thrust (closes 2.5 m) | 0 | 35 | 15 | 5 s |
  | Guard-walk / strafe (watch) | 15 | 30 | 0 | — |
  | Approach (walk/run) | 0 | 0 | 85 | — |
  Multiply by an angle factor: if |angle to player| > 60°, replace with a turn/step-to-face act (most hollows can't hit behind them).
- Reactions (interrupt handlers):
  - Player starts heal within 5 m: 60% chance to clear goals and do lunge thrust (mid) or light slash (close). Make it react to the *heal start state*, with the heal's own wind-up being the counterplay — keep the player's heal long enough that a mid-range punish is the cost of healing in range, not a guaranteed hit.
  - Player whiffs an attack (attack recovery state, enemy not hit) within 2.5 m: 40% chance to counter with light slash (DS1 `MissSwing` analogue).
  - Player guarding for > 1 s at close range: 30% chance to pick heavy (guard-break) next.
- Delayed attacks: implement as a per-attack optional "hold" frame range (animation speed → 0.1–0.2 for 0.2–0.5 s at the top of the wind-up), rolled at ~20–25% for the heavy only on a basic enemy **(uncertain)**.
- Cap repetition: never same act 3× in a row; FromSoftware's per-anim cooldown helper is the right tool.

### Gaps
- No verbatim vanilla hollow-soldier act table or `GOAL_COMMON_*` sub-goal list was retrieved. From recollection (unverified) DS1/DS3 scripts use goals like `GOAL_COMMON_ApproachTarget`, `GOAL_COMMON_Attack`, `GOAL_COMMON_ComboAttack`, `GOAL_COMMON_SidewayMove`, `GOAL_COMMON_LeaveTarget`, `GOAL_COMMON_Guard`, `GOAL_COMMON_Wait`, `GOAL_COMMON_StepSafety`, with helpers `GetRandam_Int(1,100)` and `ai:GetDist(TARGET_ENE_0)`; confirm by decompiling with [DSLuaDecompiler](https://github.com/nex3/DSLuaDecompiler) before quoting.
- No documented "delayed attack frequency" for FromSoftware enemies.

---

## 4. Telegraphs and wind-up timings, tracking then committing

### Takeaway
A DS3 enemy attack has five phases (Opening Pose → Attack Signal → Attack → End Pose → Return); the developer-analysis rule is Attack Signal + Attack ≥ 340 ms for a readable move (shorter used deliberately for difficulty), 2–4 active hitbox frames with oversized hitboxes, End Pose ≥ 170 ms before Return, and the Return (recovery) is the punish window and the main difficulty dial. Human perceive-think-act sums to ~240 ms.

### Cited Findings
- Five phases; "Attack Signal and Attack together need to have a guaranteed duration of at least 340ms"; some moves are shorter as a difficulty tool, e.g. the first Hollow at the High Wall of Lothric — [Game Developer, Anatomy of an Enemy Attack in Dark Souls 3](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)
- Hitbox "only active in 2-4 frames"; hitboxes often several times the size of the weapon; End Pose ≥ 240 ms if used as bait, ≥ 170 ms if followed by Return so the player can confirm the attack ended; Return is generally the longest phase and the window of opportunity; shorter Return = harder — [same](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)
- Model Human Processor: perceive ~100 ms, think ~70 ms, act ~70 ms; player input response measured ~60–100 ms; DS3 medium roll invincibility 433 ms from the first frame — [same](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)
- The tell is generally the start of the attack animation, often reinforced by colour/VFX; stronger attacks get more obvious tells; DmC used a multi-stage tell (prep pose, glint + sound, second short prep) — [Bart Vossen, Game Developer 2015](https://gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems)
- The DS3 anatomy article does **not** discuss tracking/turn speed during wind-up — [same](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)

### Inferences
- The prototype's existing 0.46 s (light) / 0.53 s (heavy) wind-ups exceed the 340 ms floor plus ~240 ms MHP reaction only partially: 340 ms is signal+attack, and wind-up-to-hit of 0.46 s leaves ~0.2 s after a ~250 ms reaction for roll startup — fine for a basic enemy. Suggested for the hollow **(uncertain)**: light 0.45–0.55 s to first active frame, heavy 0.7–0.9 s (with delay variant up to +0.4 s), lunge 0.6 s; active 0.07–0.13 s (2–4 frames at 30 fps ≈ 4–8 at 60 fps); recovery (Return) 0.6–0.9 s for light, 1.0–1.3 s for heavy/lunge — this is the punish window and should comfortably fit one player light attack plus roll startup.
- Tracking: rotate toward the player at high speed (e.g. 360–540°/s) during Opening Pose, low (~90–120°/s) during Attack Signal, zero from the first active frame through recovery. Commit point = start of Attack Signal (no cancel after it except stagger). Expose `track_until` and `track_speed` as `ActionData`-style windows (action time, like the player's actions) so they're tunable in `data/`.
- Delays: use on ≤ 25% of heavies, and only after the player has seen the undelayed version (e.g. not on the first heavy of an encounter).

### Gaps
- No primary frame data for specific DS/ER hollow attacks (wind-up seconds, turn rates) was found; frame-data spreadsheets exist for player weapons, not enemies.

---

## 5. Poise / stance, hyperarmor, regen delay, stance break → critical

### Takeaway
Elden Ring enemies have a hidden stance (poise) meter: normal enemies ~15–65, bosses ~80–120; it regenerates at 13/s after a delay of base/13 s since the last hit; reaching 0 gives a long stun with a riposte/critical opening that resets poise. Hyperarmor = extra poise during parts of specific actions. Player-side poise is a separate, smaller system.

### Cited Findings
- Normal enemies 15–65 poise, bosses 80–120 with exceptions (Radahn 200; Night's Cavalry 80 base but takes 20% poise damage = 400 effective) — [Elden Ring wiki.gg, Stance](https://eldenring.wiki.gg/wiki/Stance)
- Enemy poise regenerates at 13/s after a delay = base poise / 13 (65 → 5 s, 120 → 9.2 s) — [Elden Ring wiki.gg, Stance](https://eldenring.wiki.gg/wiki/Stance) (community-derived; no datamine citation on the page)
- Stance break at 0: stunned for a "significant amount of time"; a riposte/critical on the weak spot deals large damage, knocks back, resets poise, ends the stun — [Elden Ring wiki.gg, Stance](https://eldenring.wiki.gg/wiki/Stance)
- Parrying an enemy doesn't reset its stance meter; breakpoint numbers change per patch — [Fextralife Stance](https://eldenring.wiki.fextralife.com/Stance) / [GameSkinny](https://www.gameskinny.com/tips/elden-ring-every-major-poise-breakpoint-in-patch-1-09-1/) (via search summaries)
- Hyper Armor adds extra poise during part of certain actions; DS3: bigger weapons have hyperarmor toward the end of their wind-up — [Elden Ring wiki.gg, Stance](https://eldenring.wiki.gg/wiki/Stance); [Fextralife DS3 Combat](https://darksouls3.wiki.fextralife.com/Combat)
- Player (Tarnished) poise resets after a stagger and regenerates after 30 s without being hit — [Elden Ring wiki.gg, Stance](https://eldenring.wiki.gg/wiki/Stance)
- DOOM pain reactions grade from twitch → falter → stagger to communicate damage — [Tommy Thompson, Game Developer 2018](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-)

### Inferences
- Two separate meters for the hollow **(uncertain values)**:
  1. **Flinch poise** (DS-style): small, e.g. 20; player light = 12 poise dmg, heavy = 25; any hit that empties it → flinch (existing dummy reaction), refills instantly. During heavy wind-up/active frames multiply incoming poise damage by 0.3 (hyperarmor) so lights don't interrupt the heavy but heavies do (trade). Lights have no hyperarmor.
  2. **Stance** (ER-style): 50; player light 10, heavy 22, perfect-guard deflect 20; regen 13/s after a 50/13 ≈ 3.8 s no-hit delay. At 0 → stance-break stun ~2.5–3 s with a front critical (riposte) available → reset to full.
- The existing perfect-guard stagger can deal stance damage *and* trigger the short stagger; a deflected heavy could do more.
- Show the stance bar (or a debug overlay) while tuning; FromSoft hides it, which the prototype may also do later.

### Gaps
- Stun duration on stance break and per-weapon stance damage values were not available in the sources retrieved.
- Hyperarmor multipliers are not documented on the wiki; the 0.3 value above is a design guess.

---

## 6. Defense: enemy blocking, guard rate, dodging, parrying

### Takeaway
FromSoftware's API exposes guard-related interrupts (target guard begin/finish/break, own guard success/broken, rebounded by the player's guard) and a `FindAttack` interrupt when the target starts an attack, which is how enemies block, dodge or counter in response to player attacks. General melee-design guidance: blocks and dodges are fine at moderate rates; reactive counter-attacks sharply raise difficulty and are usually reserved for higher difficulties or elite enemies.

### Cited Findings
- `INTERUPT_FindAttack` (target attacked, triggered by player HKS `act(143, 0)`), `INTERUPT_SuccessGuard`, `INTERUPT_AIGuardBroken`, `INTERUPT_AIReboundByOpponentGuard` (enemy's attack bounced off the player's guard), `INTERUPT_GuardBegin/Finish/Break` (target guard state) — [readable-ds-lua ERAiAPI AiFunc](https://eladidu.github.io/readable-ds-lua/d1/d81/class_ai_func.html)
- Dodging projectile spells is driven by the same animation-watching mechanism as heal punishes (Zullie analysis, partly conjecture) — [GamesRadar](https://gamesradar.com/heres-why-elden-ring-enemies-stab-you-every-time-you-try-to-heal)
- Counter-attacks "strongly increase the difficulty of the game and thus [are] rarely seen", mostly at higher difficulties; blocks and dodges teach which attacks fail without punishing the player — [Bart Vossen, Game Developer 2015](https://gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems)

### Inferences
- Basic hollow (sword, no shield) **(uncertain)**: on `FindAttack` within 3 m, if idle/strafing (not mid-attack): 25% raise guard (block reduces damage to ~10–20%, costs enemy stance), 10% backstep, else ignore. Never reacts while in its own attack (committed). A shield variant could have 50–60% guard while strafing.
- After blocking 2 hits in a row, 50% chance to counter with a light slash (breaks turtling by the player).
- Do not give a basic enemy parries; reserve for an elite variant (and make parry-able player attacks clearly defined first).
- `AIReboundByOpponentGuard` maps to the prototype's existing perfect-guard deflect → stagger; that's the right reaction.

### Gaps
- No sourced guard/dodge probabilities for specific FromSoftware enemies.

---

## 7. Implementation approach: BT vs utility vs FSM; Godot options; navigation; root motion

### Takeaway
FromSoftware itself uses a simple goal stack (pushdown automaton) + weighted random act selection + interrupts, scripted in Lua on top of C++ movement — i.e. "low-tech". For one enemy in Godot 4.7 a hand-written equivalent (state/goal stack in GDScript, act tables in a `.tres`) is the smallest and most transparent option; LimboAI (HSM + BT, C++ GDExtension, Godot 4.6+ build) and Beehave (GDScript BT, v2.9.3 compatible with Godot 4.7) are viable if the AI grows. Chase with `NavigationAgent3D` outside ~4 m; inside combat range, steer directly relative to the player (strafe tangent, back off along the radius).

### Cited Findings
- Elden Ring's AI: goal stack/pushdown automaton, weighted random selection, interrupts bubbling up the goal chain, goal lifetimes; goals just say "play this attack animation" and animation events handle hitboxes/timings/effects; Havok physics and Havok AI pathfinding for movement — [nega.tv](https://nega.tv/posts/low-tech-ai-of-elden-ring.html)
- LimboAI: open-source C++ plugin combining behaviour trees and hierarchical state machines; GDScript tasks/states supported; `LimboHSM` (event-based), `LimboState`, nestable; `BTState` hosts a behaviour tree inside an HSM state; HSM setup requires code (no GUI editor for HSM) — [LimboAI docs](https://limboai.readthedocs.io/en/latest/hierarchical-state-machines/create-hsm.html); asset-library build for Godot 4.6+ — [Godot Asset Library 4852](https://www.godotengine.org/asset-library/asset/4852)
- Beehave latest v2.9.3 "compatible with latest Godot 4.7", fixes a singleton conflict in 4.7.1; blackboard `set_value` API — [Beehave releases](https://github.com/bitbrain/beehave/releases)
- NavigationAgent3D: set `target_position`; call `get_next_path_position()` once per `_physics_process`, check `is_navigation_finished()`; `path_desired_distance`, `target_desired_distance`, `path_max_distance` (repath when drifting); avoidance via `avoidance_enabled` + `velocity_computed` → `safe_velocity`; updating the target every frame can cause dancing/backward glances — [Godot docs, Using NavigationAgents](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationagents.html)
- General: variety in melee games "is regulated by a context driven decision tree"; boss AI can rely on a fixed arena while regular enemies must work anywhere — [Bart Vossen, Game Developer 2015](https://gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems)

### Inferences
- Recommended architecture for this repo:
  - `EnemyBrain` (GDScript) = top-level state (`Idle/Patrol`, `Suspicious`, `Battle`, `ReturnHome`, `Staggered/Dead`) + inside `Battle` a FromSoft-style **goal queue** (`Approach`, `Strafe(dur, dir)`, `Attack(action_id)`, `Backstep`, `Guard(dur)`, `TurnTo`), each with a lifetime and Continue/Success/Failure. On queue empty → `think()` does banded weighted pick and pushes 1–3 goals (e.g. `Approach → Attack(light) → AdjustSpace`).
  - Interrupt handlers (`on_damaged`, `on_player_heal_start`, `on_player_attack_start`, `on_player_whiff`, `on_guard_rebound`) can clear the queue — subscribe to player state-change signals (the player's `ActionRunner` already knows action ids).
  - Attacks reuse the player's `ActionData`/`ActionRunner` (windows in action time: tracking, active, hyperarmor, recovery, cancel) — one data model for both sides; AI tables (`EnemyAIData.tres`: bands, weights, cooldowns, reaction chances, perception, leash) in `data/`, per the CLAUDE.md rule.
  - Prefer the hand-written stack over LimboAI/Beehave at this scope: < 400 lines, fully debuggable, no addon dependency; revisit LimboAI if more than ~3 enemy types appear.
- Movement: chase with NavigationAgent3D, repath every 0.2–0.3 s rather than every frame (per the docs' dancing warning); in battle (< ~5 m, LOS clear) skip navmesh and compute desired velocity in player-relative polar coordinates (radial term to hold preferred distance + tangential term for strafing), clamped by a navmesh/raycast edge check. Locomotion clips driven by velocity (code movement, like the player's `StrafeBlend`), attacks/backsteps/staggers by root motion so lunges and step-ins match the animation.

### Gaps
- No source compared BT vs utility vs FSM specifically for Souls-like melee; the recommendation is an inference from FromSoftware's own (simple) architecture.
- LimboAI's exact compatibility with Godot 4.7.2 was not confirmed (asset library lists "4.6+").

---

## 8. Debugging and tuning: what to expose

### Takeaway
FromSoftware-modding tools expose exactly the things worth putting in an in-game overlay: current goal stack, goal timers/lifetimes, per-act cooldowns, Lua timers/numbers, and a "force act" debug hook. Add these to the existing F1 overlay and F4 tuning panel.

### Cited Findings
- A Nexus Mods ER tool offers AI Goal Viewer / AI Viewer showing goals, cooldowns, Lua timers and Lua numbers, and can inject Lua scripts into a running game — [Nexus Mods (search summary)](https://www.nexusmods.com/eldenring/mods/9277)
- Engine debug hooks: `DbgSetLastActIdx`, `DbgGetForceActIdx` force an enemy to repeat an act — [readable-ds-lua ERAiAPI AiFunc](https://eladidu.github.io/readable-ds-lua/d1/d81/class_ai_func.html)

### Inferences
- Overlay per enemy (world-space label + 3D gizmos): perception state + suspicion meter; sight cone and hearing radius drawn; distance band and angle to player; goal queue with remaining lifetimes; last think() weight table and the rolled result; per-act cooldown timers; stance/poise bars; home point and leash radii.
- Debug commands: force act N (like `DbgGetForceActIdx`), freeze AI (enemy idles), "always attack" / "never attack", toggle reactions (heal punish, block) to isolate feel issues.
- Log each decision to `logs/combat.log` (already the convention) with band, weights, roll, chosen act, and reaction triggers, so playtests can count e.g. how often the heal punish fired.
- Smoke test (`-- --smoke`): scripted player stands at each band, verify the enemy chooses only acts valid for that band, leashes home past `maxBackhomeDist`, and punishes a heal at 3 m within the reaction chance over N trials (seeded RNG).

### Gaps
- No published FromSoftware internal debug tooling; the above is derived from modding tools and the engine's debug functions.
