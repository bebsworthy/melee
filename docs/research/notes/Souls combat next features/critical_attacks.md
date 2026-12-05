# Souls-like critical attacks: riposte and backstab

Scope: rules and numbers for spec'ing ripostes (after parry/deflect, guard break, stance break) and backstabs in a sword-only prototype with one human-sized enemy type. Prototype context: perfect-guard deflect (0.2 s window) staggers the attacker ~1.0 s (UAL `Idle_Shield_Break`), guard break (1.0 s), knockdown, lock-on.

Research date 2026-12-05. Unit caveat: FromSoftware "units" in community measurements are probably metres (ThrowParam `Dist` is documented in [m]), but the community measurements do not say so; treat those as approximately metres.

## Riposte: opening states, window, range, angle, snapping, damage, i-frames

### Takeaway
In Elden Ring a riposte (critical attack from the front) opens after a parry, after a guard break caused by stamina damage, or after a stance break. Data-driven range and angle checks then pull the two characters into a paired animation, and both are invulnerable during it. A straight sword deals roughly 3.45x its attack rating (AR) on a riposte and 2.3x on a backstab. No source gives the length of the opening in seconds. The best figure is DS1's "about one second" of parry knock-back, which matches the prototype's 1.0 s `Idle_Shield_Break`.

### Cited Findings
- **Opening states (ER):** a riposte needs one of three things: parrying the enemy (some bosses need several parries), dealing enough stamina damage to a blocking enemy to break its guard, or breaking its stance. — [Elden Ring wiki.gg: Critical Attack](https://eldenring.wiki.gg/wiki/Critical_Attack)
- **Bosses and multiple parries (ER):** some bosses need two parries to break stance, and some Remembrance bosses need three. — [Elden Ring wiki.gg: Parry](https://eldenring.wiki.gg/wiki/Parry)
- **ER stance-break riposte:** a light attack on a weak spot (most enemies have one) does a critical hit, knocks the enemy back, resets its poise and ends the stun. — [Elden Ring wiki.gg: Stance](https://eldenring.wiki.gg/wiki/Stance)
- **Sekiro deathblow opening:** a deathblow is set up by breaking posture with repeated attacks, or by deflecting an attack that makes the enemy stagger. You press Attack near a posture-broken **or unaware** enemy. The official text says "Deathblows can only be performed for a limited window, so attack quickly." — [Activision support: Sekiro game mechanics](https://support.activision.com/sekiro/articles/sekiro-shadows-die-twice-game-mechanics)
- **Sekiro, what happens if you wait:** if the deathblow isn't done "within a few seconds", the enemy recovers a small portion of posture and the fight continues. No exact number is given. — [Sekiro Fextralife: Posture](https://sekiroshadowsdietwice.wiki.fextralife.com/Posture)
- **Lies of P fatal attack:** it works only on a fully staggered ("groggy") enemy. Guides say to face the enemy and press the light attack button, and that fatal attacks "perform the same as backstabs". — [Lies of P Fextralife: Combat](https://liesofp.wiki.fextralife.com/Combat). A guide also says it can be done from in front or behind, and at a marked spot on bosses (unverified, guide-level source). — [GamerJournalist](https://gamerjournalist.com/how-to-execute-a-fatal-attack-in-lies-of-p/)
- **Length of the opening (DS1):** after a parry the enemy is thrown back "for about one second". During that staggered state it takes 40% extra damage even from normal hits. You can start the riposte by pressing R1 while still in your own parry animation (input buffered from parry recovery). — [Dark Souls wikidot: Parry](https://darksouls.wikidot.com/parry)
- **DS1 parry frame data (for comparison with the prototype's 0.2 s deflect):** parry active frames are 6–8 and recovery 10–15 (total 17–21 frames; at 30 fps that is about 0.2–0.27 s active). The page gives frame counts only, not the frame rate; 30 fps is an assumption. — [Dark Souls wikidot: Parry](https://darksouls.wikidot.com/parry)
- **ER parry tweak:** patch 1.12 made the parry window appear 2 frames (~0.07 s) earlier. — [Elden Ring wiki.gg: Parry](https://eldenring.wiki.gg/wiki/Parry)
- **Riposte range (DS1, measured):** the maximum distance was estimated at 2.15–2.20 "units". The author says this was harder to test and less precise than the backstab measurement. The riposte angle was not measured. — [illusorywall (Tumblr): DS1 backstab and parry ranges](https://www.tumblr.com/illusorywall/122484867204/dark-souls-1-a-closer-look-at-backstab-and-parry)
- **Data model for the range and angle checks:** FromSoftware drives both backstabs and ripostes through `ThrowParam`. Riposte (`throwType` 8, "Parry/Riposte") and backstab (`throwType` 1) are rows with these fields:
  - `Dist`: effective distance in metres.
  - `DiffAngMin` / `DiffAngMax`: range of the Y-axis angle between the attacker's facing and the target's facing.
  - `diffAngMyToDef`: maximum angle between the attacker's forward vector and the direction to the target.
  - `upperYRange` / `lowerYRange`: height band.
  - `_start` variants of all of the above: a separate check used when the throw starts.
  - `atkAnimId` / `defAnimId`: the paired attacker and victim animations.

  Sources: [libER THROW_PARAM_ST](https://dasaav-dsv.github.io/libER/df/d76/structfrom_1_1paramdef_1_1THROW__PARAM__ST.html); [Souls Modding Wiki: ThrowParam (BB)](https://soulsmodding.com/doku.php?id=bb-refmat%3Aparam%3Athrowparam)
- **Snap or warp:** `ThrowParam` has `adsrobModelPosInterpolationTime`, "Model position interpolation time during adsorption [s]", so the victim is lerped into place over a set time rather than teleported. It also has `atkSorbDmyId` / `defSorbDmyId` (the dummy-poly attach points on each side), `isTurnAtker` ("Does the throwing side turn?") and `throwFollowingEndEasingTime`. — [libER THROW_PARAM_ST](https://dasaav-dsv.github.io/libER/df/d76/structfrom_1_1paramdef_1_1THROW__PARAM__ST.html)
- **Invulnerability:** an ER PvP lexicon says the riposte "keeps you and your opponent in i-frames during the animation". — [Elden Ring PvP Lexicon (community Google Doc), as quoted in search results](https://docs.google.com/document/d/1dTJsUb28vCvyTeQZPOMY5KFei4MG9TfLqHzkrvPzvXQ/mobilebasic). In DS1/Demon's Souls both participants are invincible during the joint animation. — [critpoints: The Majesty of DS3's Backstab](https://critpoints.net/2017/06/10/the-majesty-of-dark-souls-3s-backstab/)
- **Damage (ER):** critical attacks deal "roughly 2.5 to 4 times" a regular attack and lock both characters in a long animation. Multipliers on weapon AR (backstab / riposte):
  - Straight swords, katanas, curved swords, light greatswords, twinblades: **230% / 345%**
  - Daggers: 294% / 420%
  - Greatswords: 220% / 275%
  - Colossal weapons: 220% / 263%

  Ripostes generally have about 25–30% more attack power than backstabs. The weapon's "Critical" stat multiplies on top: stat/100, e.g. Miséricorde 140 = x1.4. Ripostes against large foes hit twice. — [Elden Ring wiki.gg: Critical Attack](https://eldenring.wiki.gg/wiki/Critical_Attack)
- **Defensive counters to crits (ER):** Crucible Scale talismans cut critical damage taken by 30%. The Dagger Talisman adds +17% critical damage. — [Elden Ring wiki.gg: Critical Attack](https://eldenring.wiki.gg/wiki/Critical_Attack)
- **Riposting into a combo:** if you riposte at the start of an enemy's combo you may get hit mid-attack. (Guide-level source, cited from search results only.) — [Windows Central: Elden Ring melee guide](https://windowscentral.com/elden-ring-melee-combat-guide)

### Inferences
- **Window:** the prototype's 1.0 s deflect stagger (`Idle_Shield_Break`) and 1.0 s guard break fit DS1's "about one second" closely. Make the riposte window equal to the victim's stagger state: open from deflect-confirm to roughly 0.1–0.2 s before the stagger clip's recovery blend starts. Accept the riposte input from the player's own deflect recovery (DS1 buffers R1 from inside the parry animation). Put the window length in a `data/` resource. A starting value of 0.9–1.2 s is reasonable (my estimate, not sourced).
- **Range and angle starting values (prototype, my estimate):**
  - Distance ≤ 2.0 m (DS1 measured ~2.15–2.2 units; a human-sized enemy and a straight sword justify slightly tighter).
  - Attacker facing the victim within ±45–60° (`diffAngMyToDef`).
  - Victim's facing roughly opposite the attacker's (facing difference ≥ 120°), i.e. they face each other.
  - Height band about ±0.5 m.

  These are design guesses shaped like `ThrowParam`; no fetched source gives FromSoftware's actual riposte angles.
- **Snap:** copy FromSoftware's "adsorption with interpolation time". On trigger, compute the victim's target transform from the attacker (sync offset authored per paired clip) and lerp position and yaw over a short, data-driven time, e.g. 0.1–0.2 s (my estimate). Because lock-on already exists, also rotate the attacker toward the victim (`isTurnAtker`).
- **Damage:** with only straight swords, a straight sword's ER multipliers are a sensible baseline: riposte ≈ 3.45x and backstab ≈ 2.3x a light attack's damage. Riposte is higher than backstab because it costs a risky deflect.
- **I-frames:** make both attacker and victim invulnerable for the whole paired animation. With one enemy type and no multiplayer the critpoints concern about "abusing" this to dodge other attacks matters little, but it does matter once there are 2+ enemies: a riposte then protects the player from the others. Decide deliberately; FromSoftware lets it protect.
- **Without a riposte:** apply DS1's "40% extra damage while staggered" rule, so that a normal light attack during the opening is not worthless.

### Gaps
- No source found gives ER, DS3 or Sekiro riposte or deathblow window lengths in seconds or frames. Sekiro and the Lies of P guides only say "a few seconds".
- No dump of actual `ThrowParam` values (Dist, DiffAng*, interpolation time) for any game was found. Only field definitions and DS1 community measurements are available.
- No numeric riposte angle was found for any title.
- The ER PvP lexicon was cited from search-result quotes and not fetched in full.

## Backstab: detection cone, distance, target state, DS1/DS3/ER differences, multiplier, anti-abuse

### Takeaway
The best hard numbers are from DS1: backstab when within ±60° of directly behind the target and within 1.5 units. DS1 measured that angle against the facing the target had when its current animation started, not its live facing. DS3 replaced the instant 0-frame grab with a stab animation that has a live unblockable "check" hitbox. If the check fails, the move continues as a normal stab, which made backstab fishing and the "frontstab" glitch possible. ER limits backstabs on bosses with a body shape different from the player's to stance-broken targets, and changed PvP angles in patch 1.10.

### Cited Findings
- **DS1 measured cone:** ±60° from the target's back direction. Exactly 60.00° worked and 60.02° failed. — [illusorywall (Tumblr)](https://www.tumblr.com/illusorywall/122484867204/dark-souls-1-a-closer-look-at-backstab-and-parry)
- **DS1 measured distance:** a maximum of 1.5 units, the same for all weapon types (spear, fist). — [illusorywall (Tumblr)](https://www.tumblr.com/illusorywall/122484867204/dark-souls-1-a-closer-look-at-backstab-and-parry)
- **DS1 facing quirk:** the game checks the direction the enemy faced when its current animation started, not where its back visibly is. This is why some backstabs look illegitimate (example: during a parry recoil). A visible "pull" toward the enemy happens at the start of the backstab. — [illusorywall (Tumblr)](https://www.tumblr.com/illusorywall/122484867204/dark-souls-1-a-closer-look-at-backstab-and-parry)
- **Demon's Souls / DS1 trigger:** R1 inside the activation area behind the enemy starts the backstab with no windup, like a "0 frame throw". Both characters are invincible. You can't backstab while your shield is raised. — [critpoints: DS3's backstab](https://critpoints.net/2017/06/10/the-majesty-of-dark-souls-3s-backstab/)
- **DS2:** a short unblockable punch must land first, then it cancels into the backstab. Per critpoints this greatly reduced backstabs' role in PvP. — [critpoints](https://critpoints.net/2017/06/10/the-majesty-of-dark-souls-3s-backstab/)
- **Bloodborne:** you must land a fully charged R2 from behind. The enemy becomes vulnerable to a throw-like "visceral" follow-up. — [critpoints](https://critpoints.net/2017/06/10/the-majesty-of-dark-souls-3s-backstab/)
- **DS3:** R1 in range starts a dedicated backstab animation. At a set point in it, an invisible unblockable hitbox appears. If the enemy is still close, it forces the joint backstab and cancels the enemy's action. If not, your animation continues as a slower normal stab. — [critpoints](https://critpoints.net/2017/06/10/the-majesty-of-dark-souls-3s-backstab/)
- **Backstab fishing:** a player quote calls it "a menace since demon's souls". GamesRadar reports that ER made backstabs harder to land, but also "accidentally revives" the DS3 frontstab. — [GamesRadar (search snippet; article body could not be fetched)](https://gamesradar.com/elden-ring-accidentally-revives-the-notorious-dark-souls-3-frontstab-backstab)
- **ER trigger and restrictions:**
  - Light attack while behind a roughly human-sized foe.
  - Human-sized bosses with a body different from the player's (e.g. Margit) can only be backstabbed when stance-broken.
  - Whips, bows, staves, seals, torches and shields cannot crit.
  - Patch 1.10 (PvP only) extended critical-hit angles, increased critical damage, reduced recovery after a missed critical, and increased poise damage of attacks that follow a missed critical.

  — [Elden Ring wiki.gg: Critical Attack](https://eldenring.wiki.gg/wiki/Critical_Attack)
- **ER PvP vs PvE:** a guide says PvP backstab requirements are stricter than PvE to allow for latency (guide-level source, from search results). — [WePC: Elden Ring backstab](https://www.wepc.com/gaming/elden-ring/how-to-backstab-guide/)
- **Multiplier:** see the table above. Straight sword backstab = 230% of AR versus 345% for a riposte. Against small foes backstab and riposte have equal attack power. — [Elden Ring wiki.gg: Critical Attack](https://eldenring.wiki.gg/wiki/Critical_Attack)
- **Sekiro / Lies of P:** unaware enemies can be deathblowed. Sekiro's Ninjutsu unlock comes from a "Backstab Deathblow". — [Activision support: Sekiro](https://support.activision.com/sekiro/articles/sekiro-shadows-die-twice-game-mechanics). Lies of P: sneaking up on enemies allows a backstab. — [Lies of P Fextralife: Combat](https://liesofp.wiki.fextralife.com/Combat)
- **Design critique:** Nioh removed backstabs and gives bonus damage from behind instead, which critpoints calls a cleaner alternative to paired animations. — [critpoints: What the Heck is Paired Animation?](https://critpoints.net/2020/03/24/what-the-fuck-is-paired-animation/)

### Inferences
- **Recommended prototype rule (DS1 geometry with ER restrictions):**
  - Distance ≤ 1.5 m.
  - Attacker inside a ±60° cone behind the victim, measured against the victim's facing.
  - Attacker facing the victim within about ±45°.
  - Light-attack input.
  - Victim not in a turning, attacking-with-tracking or guarding-facing-you state.

  Use the victim's current facing rather than DS1's stale "facing at animation start", which is the root of the DS1 and DS3 weirdness. Alternatively, use the stale facing only while the victim is locked in a non-turning animation such as stagger.
- **Anti-fishing options:**
  - (a) Instant DS1-style trigger, but require the victim to be idle, walking or recovering, never mid-turn. This is simplest for a single-player prototype.
  - (b) DS3-style stab with a late check, which costs commitment on a whiff. ER 1.10's "reduced recovery after a missed crit" shows that a whiff penalty needs tuning.

  For PvE with one enemy type, (a) plus excluding the enemy's attack-tracking frames is enough.
- **Facing check:** because the enemy turns toward the player during its attacks, re-evaluate the cone every frame. The backstab should only be live when the enemy's turn-rate limit has left its back exposed (e.g. during a long recovery or a committed lunge). This gives the player an earned opening, not a fishing exploit.
- **Unaware enemies:** if stealth is added, allow the backstab on an unaware enemy regardless of state (Sekiro rule).

### Gaps
- No DS3 or ER numeric cone or distance values were found. The 1.10 PvP angle extension has no published numbers.
- The GamesRadar article body (ER frontstab specifics) could not be fetched.
- I found no explicit source saying whether ER PvE backstabs require the enemy to be idle. The wiki only says "behind a roughly human-sized foe".

## Stance, posture and groggy as an opener

### Takeaway
All three systems are a hidden or visible meter that attacks and deflects drain. In ER the meter refills after a delay, in Sekiro it refills continuously at a rate scaled by remaining HP, and in Lies of P a white HP-bar outline signals readiness and a charged attack is needed to trigger the stagger. When the meter breaks, the enemy is briefly open to a critical from the front.

### Cited Findings
- **ER enemy poise ("stance"):**
  - Normal enemies have 15–65 base poise; bosses 80–120.
  - Poise regenerates at 13 points per second after a delay of base poise ÷ 13 seconds (65 poise → 5 s delay; 120 → 9.2 s; Radahn's 200 → 15.4 s).
  - At zero poise the enemy is stance-broken for "a significant amount of time" (no number given).
  - Some enemies take reduced poise damage (e.g. Night's Cavalry takes 20%).
  - The player's own poise regenerates after 30 s without being hit.

  — [Elden Ring wiki.gg: Stance](https://eldenring.wiki.gg/wiki/Stance)
- **Sekiro posture:**
  - A deflect fills Sekiro's posture slightly and the attacker's a lot. Consecutive deflects do more posture damage.
  - Successful deflects can fill Sekiro's bar but never break it.
  - Blocking and taking damage fill Sekiro's gauge without affecting the attacker.
  - Sekiro's posture starts recovering after ~1 s without posture damage; enemy posture has no such delay.
  - No recovery while attacking, sprinting or staggered. Holding guard greatly speeds recovery.
  - Recovery scales with remaining vitality: 100–75% → 100% rate, 75–50% → 66%, 50–25% → 33%, 25–0% → 1%.
  - Firecrackers pause enemy posture recovery.
  - If no deathblow is done "within a few seconds" of a break, the enemy recovers some posture.

  — [Sekiro Fextralife: Posture](https://sekiroshadowsdietwice.wiki.fextralife.com/Posture)
- **Sekiro, official text:** "Vitality affects Posture recovery". Tough enemies need multiple deathblows, shown as red markers above the vitality bar. — [Activision support: Sekiro](https://support.activision.com/sekiro/articles/sekiro-shadows-die-twice-game-mechanics)
- **Lies of P groggy:**
  - Groggy builds from consecutive hits, charged attacks and perfect guards, and these stack.
  - The HP bar flashes a white border when the enemy is ready to be staggered.
  - A charged (heavy) attack while the border is white staggers it.
  - Then a light attack in front of the enemy performs the fatal attack.

  — [Lies of P Fextralife: Combat](https://liesofp.wiki.fextralife.com/Combat); [Gamepressure: Groggy](https://www.gamepressure.com/lies-of-p/groggy/zc10d6a)
- **Lies of P timing and the basic-attack trap:** the white-border window lasts "a few seconds" (no exact number). — [Gamepressure](https://www.gamepressure.com/lies-of-p/groggy/zc10d6a). A Steam user reported that a charged attack did not always break a boss, and that a basic attack after the stagger triggered the riposte. — [Steam discussion (anecdotal)](https://steamcommunity.com/app/1627720/discussions/0/3806153138197531109)

### Inferences
- **Prototype stance model (ER-style, data-driven):** `stance_max` (e.g. 50–65 for a human enemy, by analogy with ER's 15–65 range), `regen_delay = stance_max / regen_rate`, and `regen_rate` ≈ 13/s. Each attack's `ActionData` gets a `stance_damage` value. Deflects deal large stance damage (Sekiro), guard hits deal some, and charged heavies deal the most (Lies of P). At 0 the victim plays a stance-break stagger reusing the deflect-stagger path but longer (e.g. 2–3 s, my estimate since no source gives seconds), and the riposte rule from section 1 applies. After the riposte, stance resets to full (ER).
- **Linking the three openers:** perfect deflect (instant opening, ~1 s), guard break (1.0 s, from stamina), and stance break (longer, from accumulated damage) can all set one `crit_open` flag on the enemy, with per-source durations. The riposte check then reads only that flag plus geometry. This mirrors ER, where all three open the same riposte.
- **Optional Sekiro twist:** scale `regen_rate` by remaining HP, so that damage pays off toward a stance break.

### Gaps
- No published seconds for ER stance-break stun, the Sekiro deathblow window, or the Lies of P groggy and white-border duration.
- No ER stance damage values per attack type (charged heavy, jump) were found in the fetched page.

## Implementation: aligning the paired animation and timing the victim's reaction

### Takeaway
Shipped systems use a sync joint or attach point. Either the victim is moved to the attacker's sync point ("host as anchor") or the attacker is moved to the victim ("guest as anchor"). Position is interpolated over a short, data-set time rather than snapped. Both actors run authored, frame-matched clips. Character collision usually stays on, and failed translation is handed to the other actor.

### Cited Findings
- **FromSoftware `ThrowParam` positioning fields:**
  - `atkSorbDmyId` / `defSorbDmyId`: the attach dummy points on each side.
  - `adsrobModelPosInterpolationTime`: position interpolation time during adsorption, in seconds.
  - `isTurnAtker`: whether the thrower turns.
  - `throwFollowingType` / `throwFollowingEndEasingTime`: how positions are tracked during the throw, and eased out at the end.
  - `isEnableCorrectPos_forThrowAdjust`: returns positions to an equivalent of flat ground at adsorption.
  - `isEnableThrowFollowingFeedback`: prevents digging into walls while following the throw.
  - `isEnableThrowFollowingFallAssist`: prevents falling when following is released.
  - `sphereCastRadiusRateTop/Low` and `isSkipSphereCast`: an obstruction sphere cast between the two.
  - `atkAnimId` / `defAnimId`: the matched pair of clips.

  — [libER THROW_PARAM_ST](https://dasaav-dsv.github.io/libER/df/d76/structfrom_1_1paramdef_1_1THROW__PARAM__ST.html)
- **Insomniac's Spider-Man "synced animations":**
  - A host (attacker) and guest (victim) play complementary clips.
  - A sync joint on the host is matched in position and orientation to a point on the guest.
  - Rotation is aligned separately from translation. Usually both turn to face each other along the centre line; for some moves an external, code-set anchor is used instead.
  - For translation, "guest-as-anchor" (the attacker moves to the victim) is the primary mode. "Host-as-anchor" is used when the attacker can't move.
  - Character movement and collision stay active. If one actor hits the environment, the leftover translation passes to the other.
  - Cameras hide height mismatches. Only two participants are supported.

  — [Spider-Man 2 AI mechanics: Synced Animations](https://spiderman-2-ai-mechanics.vercel.app/synced-animations)
- **Unreal Contextual Animation and Motion Warping:**
  - The victim is the primary (reference) actor, and the attacker is warped to a warp point defined from the authored scene.
  - The warp happens inside a Motion Warping notify window on the attacker's root-motion montage. A shorter window makes the attacker arrive faster.
  - The animation sets have selection criteria (cone, distance, trigger area) and per-set collision behaviour.
  - Each set holds one montage per participant, authored together.

  — [vorixo: Contextual Animation](https://vorixo.github.io/devtricks/contextual-anim); [Epic: Motion Warping docs](https://dev.epicgames.com/documentation/en-us/unreal-engine/motion-warping-in-unreal-engine)
- **Naughty Dog (Uncharted 2):** according to a forum post, their GDC animation talk covers aligning characters at anchor points relative to other characters. I did not verify the talk directly. — [Unreal forum thread on paired animations](https://forums.unrealengine.com/t/setting-up-paired-animations-for-example-grabbing-another-player/20644)
- **Design caution:** paired animations "erase specific circumstances", because spacing and velocity before the trigger don't matter. Snapping should be limited. Invulnerability is common because interrupting a paired animation is hard to resolve. — [critpoints: Paired Animation](https://critpoints.net/2020/03/24/what-the-fuck-is-paired-animation/)
- **Victim reaction in ER:** the riposte knocks the enemy back and resets its poise, ending the stun. — [Elden Ring wiki.gg: Stance](https://eldenring.wiki.gg/wiki/Stance)
- **Victim reaction in DS1:** after a parry the victim is thrown back for "about one second" before the riposte. — [Dark Souls wikidot: Parry](https://darksouls.wikidot.com/parry)

### Inferences
- **Godot recipe (my synthesis of the sources above):**
  1. On riposte or backstab confirm, set `crit_lock` on both actors and disable their character-vs-character collision (keep world collision).
  2. Compute the victim's target transform = attacker transform × authored `sync_offset` (per crit type; e.g. the victim 0.9–1.1 m in front, facing the attacker for a riposte, or facing away for a backstab). Alternatively move the attacker to the victim (Spider-Man's primary mode), which keeps the AI-controlled enemy grounded.
  3. Lerp position and slerp yaw over `align_time` (0.1–0.2 s, data-driven, mirroring `adsrobModelPosInterpolationTime`).
  4. Start both clips on the same physics frame and drive both from one shared `ActionRunner` clock, so hit and reaction frames line up.
  5. Apply damage at the attacker's hit frame (or at two frames for a two-hit riposte).
  6. Release: victim to knockdown, then get-up; attacker to recovery. Re-enable collision only after separation, or push apart.
- **Fallback for missing paired clips:** since UAL and Quaternius have no authored paired crit clips, a pragmatic stand-in is a strong stab clip for the attacker and the existing knockdown and get-up for the victim. Time the knockdown start to the stab's hit frame, which `anim_viewer --sweep` can measure. Validate the alignment with `--shots=` renders.
- **Victim timeline (my estimate, to be tuned):** stagger (existing 1.0 s) → crit hit reaction (0.3–0.5 s) → knockdown on the ground (1.0–1.5 s) → get-up (clip length). Keep the victim invulnerable from crit start until get-up begins, so no extra free hit lands on a downed victim. FromSoftware ripostes typically leave the attacker recovered first, but no sourced numbers for that were found.
- **Obstruction:** before committing, sphere-cast between the two actors (FromSoftware has `sphereCastRadiusRate*`), so a crit never triggers through a pillar.

### Gaps
- No FromSoftware frame data on alignment time, victim knockdown length or wake-up i-frames was found.
- The Spider-Man source gives no blend durations.
- No GDC talk on Souls crits was located; the Naughty Dog reference is second-hand.

## Prompts and UI for critical opportunities

### Takeaway
FromSoftware's Souls games and ER show no prompt for backstabs or ripostes; the player reads the enemy's stagger pose. Sekiro shows a red marker on the enemy's body when a deathblow is available. Lies of P flags readiness with a white outline on the HP bar before the stagger. A visible "crit available" mark is common in post-Souls games and lowers the skill floor.

### Cited Findings
- **Sekiro:** "You will know a Deathblow is available when you see a red marker on your opponent's body". A separate set of red markers above the vitality bar counts how many deathblows are still needed. — [Activision support: Sekiro](https://support.activision.com/sekiro/articles/sekiro-shadows-die-twice-game-mechanics)
- **Lies of P:** the HP bar "will flash with a white border" when the enemy can be staggered. — [Lies of P Fextralife: Combat](https://liesofp.wiki.fextralife.com/Combat). A guide mentions that the "slash indicator" can be missed if you use a basic attack instead of a charged attack while the bar is white (guide-level source, from search results). — [Samurai Gamers: Fatal Attack guide](https://samurai-gamers.com/lies-of-p/fatal-attack-guide/)
- **ER:** the wiki describes the trigger only as "hitting the light attack button while behind" or after a parry, guard break or stance break. No on-screen prompt is described. — [Elden Ring wiki.gg: Critical Attack](https://eldenring.wiki.gg/wiki/Critical_Attack)

### Inferences
- Since the prototype has lock-on, show a small mark on the locked target's `lock_point()` while `crit_open` is true and the geometry check passes (Sekiro style). This gives instant feedback on whether the range and angle rules are tuned right. It could be a debug option first, and kept if playtests show players miss openings.
- The F1 overlay should also show `crit_open` remaining time and the live distance and angle against the thresholds, which is useful for tuning the cone.

### Gaps
- None of the fetched sources explicitly confirm that ER and DS have no crit prompt; it is stated by omission. Lies of P's exact on-body indicator during groggy is not documented in the fetched pages.
