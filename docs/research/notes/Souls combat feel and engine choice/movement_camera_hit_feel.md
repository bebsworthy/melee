# Souls-like third-person melee "game feel": movement, root motion, animation blending, camera/lock-on, hit feedback, input

Scope: how to make a third-person sword fighter prototype feel weighty and responsive. Researched December 2026.

Source quality: FromSoftware has never published movement or camera tuning values, and this research found no datamine that converts Elden Ring, Dark Souls, Bloodborne, Sekiro, or Lies of P movement into m/s, deg/s, or camera distances. Most hard numbers below come from engine templates (Unity Starter Assets, Unreal docs), Smash Bros. (Sakurai), game-feel tutorials, and community frame data. Any value not tied to a source is labeled **[estimate]**. Frame counts assume 60 fps (1 frame = 16.7 ms) unless they are marked as 30 fps.

---

## 1. Movement model: speeds, acceleration, turn rate, walk vs run, root motion vs capsule

### Takeaway
No published FromSoft movement numbers exist. The engine templates that most souls-like prototypes start from use about 2 m/s walk/jog and about 5.3 m/s sprint (Unity), with high acceleration and turning toward the stick in about 0.1 s. For a prototype, drive locomotion from code on the capsule and use root motion only for committed actions (attacks, rolls, hit reactions). Those actions should also lock or limit rotation.

### Cited Findings
- Unity Starter Assets ThirdPersonController defaults: `MoveSpeed = 2.0` m/s ("Move speed of the character in m/s"), `SprintSpeed = 5.335` m/s, `RotationSmoothTime = 0.12` s (range 0–0.3; how fast the character turns to face the movement direction), `SpeedChangeRate = 10.0` (acceleration/deceleration for smoothing walk↔run). The sprint toggle picks SprintSpeed when held and MoveSpeed otherwise. — [gist copy of script](https://gist.github.com/bzgeb/715653b15b143a243a7992c5f4d6c5b1); [velog breakdown (SpeedChangeRate 10)](https://velog.io/@_hoya_/Unity-ThirdPersonController); [Unity blog on Starter Assets](https://unity.com/blog/games/say-hello-to-the-new-starter-asset-packages). Caveat: SpeedChangeRate=10 comes from third-party copies, not Unity's official page. One project overrides these to moveSpeed 3 / sprintSpeed 5.5 with rotationSmoothTime 0.12 ([commit diff](https://git.soton.ac.uk/pn1g19/aiolos-array/-/commit/2d36b68d867a18a8b32f7ca1359398dc1652ae3b.diff)).
- Unreal's template character speed is widely reported as too fast for slow or weighty games. One user reports a default walk speed of 600 (cm/s = 6 m/s) on their character. A forum reply says, without certainty, that the default yaw RotationRate is 360 deg/s and suggests about 100 deg/s for slower turning. — [UE forum: modify Third Person speed](https://forums.unrealengine.com/t/how-do-i-modify-third-person-movement-speed/286305); [UE forum: 3rd person template rotation speed](https://forums.unrealengine.com/t/3rd-person-template-rotation-speed/15165). (I could not confirm the actual UE5 template defaults. See Gaps.)
- Root motion in Unreal: during a root-motion animation, "the movement that was set up by the animator temporarily becomes the driving force of the capsule". The root bone should sit at the origin so the capsule's movement can be separated from the animated movement. — [Epic: Root Motion](https://dev.epicgames.com/documentation/unreal-engine/root-motion-in-unreal-engine)
- A common root-motion problem: when root motion drives an attack, the character cannot turn during it unless code takes rotation control for the attack's duration. Snapping rotation after the animation ends is fragile and can cause progressive tilting. If the capsule rotates around a mesh that is not centered on it, the character appears to slide. — [UE forum: rotate during root-motion animation](https://forums.unrealengine.com/t/how-to-rotate-character-during-animation-with-rootmotion/2005481); [UE forum: capsule skewing after root-motion attack](https://forums.unrealengine.com/t/why-is-capsule-scewing-after-using-root-motion-special-attack/454604.md); [UE forum: sliding when aiming](https://forums.unrealengine.com/t/character-is-sliding-when-aiming/1819325/2)
- Elden Ring walk is a modifier. On keyboard, Alt toggles walk while W/S move. — [Elden Ring keyboard guide (gamerguides)](https://gamerguides.com/elden-ring/guide/gameplay/tips-and-tricks/how-to-optimise-controls-for-keyboard-and-mouse); [Gamepressure keybinds](https://www.gamepressure.com/elden-ring/keybinds/z4f617)
- Elden Ring's equip-load roll tiers: Light ≤30% load, Medium ≤70%, Heavy >70%, Overloaded >100% (no rolling). Lighter load gives longer roll distance and faster recovery. — [Fextralife Equip Load](https://eldenring.wiki.fextralife.com/Equip+Load); [eldenring.wiki.gg Equip Load](https://eldenring.wiki.gg/wiki/Equipment_Load)
- Enemy-facing reference (applies to the player too): one indie dev gives enemies "slight tracking" on attack orientation only, not distance, so players can't trivially dodge behind them. Players complain about 180° instant pivots during attack wind-up. — [itch.io devlog post](https://itch.io/post/9970326); [ATLYSS Steam thread](https://steamcommunity.com/app/2768430/discussions/0/797841122761249977/); [Last Epoch forum](https://forum.lastepoch.com/t/enemies-should-not-be-able-to-turn-while-theyre-winding-up-an-attack/19129)

### Inferences
- The Souls pattern, from observation and not from any published source: free locomotion is responsive, nearly instant to start, and turns quickly toward the stick. Commitment starts when the player presses attack or roll. FromSoft games let the player pick the attack or roll direction from the stick on the first few frames, then lock or heavily limit rotation for the rest of the animation. The "weight" lives mostly in the commitment windows (wind-up, recovery, stamina), not in sluggish locomotion. **[estimate / practitioner consensus]**
- Code-driven capsule locomotion is easier to tune for responsiveness (exact speeds, acceleration, turn rate, no foot-slide risk if you use stride-warping or speed-matched blendspaces). Root-motion locomotion gives better foot contact and more weight but adds input latency through start/stop animations. A prototype should start with capsule locomotion and add root motion per action.
- Stick magnitude should map to walk vs run with a threshold, as in Souls games, where tilting the stick partway walks. A threshold around 0.5 normalized magnitude after the deadzone is typical. **[estimate]**
- Start and stop animations: keep any input-blocking portion to 0.1 s or less. Let the player cancel a stop animation into any action immediately. **[estimate]**

### Gaps
- No sourced m/s values for Dark Souls, Elden Ring, Bloodborne, Sekiro, or Lies of P walk, run, or sprint. A Nexus mod ([Elden Ring mod 8408](https://www.nexusmods.com/eldenring/mods/8408)) mentions sprint being "50% faster", but it is unclear whether that describes the game or the mod's default, so I did not treat it as fact.
- No sourced FromSoft turn rate (deg/s) or exact frame window for rotating at the start of an attack.
- I could not verify the official UE5 Third Person template defaults (MaxWalkSpeed, RotationRate, BrakingDecelerationWalking, TargetArmLength) from a primary source.

---

## 2. Root motion in attacks and rolls; motion warping / attack magnetism

### Takeaway
Attack lunges and roll distance should come from authored root motion so that motion and pose stay in sync. Then warp or scale that root motion at runtime toward a locked or nearby target (attack magnetism) and by equip load (roll distance). Unreal's Motion Warping plugin is the standard tool and supports translation and rotation warp windows with clamped targets.

### Cited Findings
- Unreal Motion Warping adjusts a character's root motion at runtime to align with a target. You add Motion Warping windows (notify states) to a montage, then set a named warp target from Blueprint with `Add or Update Warp Target` (or `...from Transform`) before or while playing. — [Epic: Motion Warping](https://dev.epicgames.com/documentation/en-us/unreal-engine/motion-warping-in-unreal-engine)
- Warp types: **Skew Warp** warps root motion so the character's location and rotation at the end of the window match the target. **Scale** scales root motion uniformly. Options include Warp Translation, Ignore Z Axis, Warp Rotation, Rotation Type (Default = match target rotation, Facing = face the target), and Warp Rotation Time Multiplier (for example, 0.5 on a 2 s window finishes rotation in 1 s). Requires the Motion Warping plugin, EnableRootMotion on the animation, and a MotionWarpingComponent. — [Epic: Motion Warping](https://dev.epicgames.com/documentation/en-us/unreal-engine/motion-warping-in-unreal-engine)
- Elden Ring roll i-frames (30 fps counts): light and medium rolls have 13 i-frames, light has 8 recovery frames, and the heavy roll has 12 i-frames with 16 recovery frames (Fextralife). Lighter load also means longer roll distance. Sources disagree: wiki.gg lists heavy at 13 i-frames. Frame counts roughly double at 60 fps while the time in seconds stays the same. — [Fextralife Equip Load](https://eldenring.wiki.fextralife.com/Equip+Load); [eldenring.wiki.gg I-Frames](https://eldenring.wiki.gg/wiki/Invincibility_Frames). Conversion: 13 frames at 30 fps ≈ 0.43 s of invulnerability.
- The Elden Ring medium roll is described as having "significantly reduced roll distance" compared with light. — [progameguides](https://progameguides.com/elden-ring/how-to-dodge-faster-in-elden-ring-how-to-increase-your-i-frames-explained/) (secondary guide)

### Inferences
- Magnetism recipe: in the wind-up window of each attack, if a target is locked (or a soft target lies within about 3–4 m and about 60° of the stick direction), warp translation so the strike point lands at about weapon reach from the target. Clamp the extra distance to roughly ±1–1.5 m, rotate to face over about 0.1–0.15 s, and turn warping off during active and recovery frames so the player can still whiff. **[estimate]**
- Roll distance from root motion: author one roll animation and scale its root-motion translation by equip tier (for example 1.0 light, 0.85 medium, 0.7 heavy) rather than authoring three rolls. This mirrors Elden Ring's load tiers. The ratios are **[estimate]**.
- Rolls should pick their direction from the stick on frame 0 (in lock-on: relative to the camera or target). If there is no stick input, do a backstep.

### Gaps
- No primary-source FromSoft documentation on how their attack tracking or magnetism works (distance limits, angles, frames).
- No measured roll distances in metres for any FromSoft title.

---

## 3. Animation blending: locomotion↔attack blend times, 8-way strafing, layering, additive hit reactions, foot IK

### Takeaway
I found no primary sources with concrete blend times for FromSoft games or published AAA melee titles. The guidance below is practitioner convention and is marked as estimates. The consistent principle: blends *into* attacks are near-instant so input feels immediate. Blends *out of* attacks into locomotion can be longer and smoother. Lock-on locomotion uses a 2D directional blendspace, and guard is a separate upper-body layer.

### Cited Findings
- Cinemachine/Unity and Unreal sources found here do not specify blend times. The UE forums discuss stepping and directional animations in blendspaces driven by capsule direction changes when using root motion. — [UE forum: step into directional animations in blendspace](https://forums.unrealengine.com/t/step-into-directional-animations-in-blendspace/603608/2)
- Sakurai (Smash): the hit-flinch pose transitions to the hurt animation over **4 frames during hitstop**. This is a concrete short blend into a hit reaction, hidden inside the freeze. — [Source Gaming translation of Sakurai's Famitsu column vol. 490](https://sourcegaming.info/2015/11/11/thoughts-on-hitstop-sakurais-famitsu-column-vol-490-1/)
- Sakurai's "Eight hit stop techniques" list includes "blend frames into the damage pose" (frame interpolation) as one of the eight. — [Nintendo Wire summary](https://nintendowire.com/news/2022/12/12/this-week-in-sakurai-12-5-12-11-fine-tuning-hit-stop-and-cheating-the-system/)

### Inferences (all **[estimate]**)
- Locomotion → attack: 0–0.05 s blend (0–3 frames at 60 fps), or an inertialization blend of about 0.1 s. The first active pose must appear within about 1–2 frames of input acceptance.
- Attack → attack (combo chain): about 0.05–0.1 s, triggered at a "combo window open" notify.
- Attack recovery → locomotion: about 0.15–0.25 s. Use a "can-cancel-to-move" notify late in recovery, and a "can-cancel-to-roll" notify earlier.
- Roll start: 0–0.05 s (must feel instant). Roll end → locomotion: about 0.2 s.
- Lock-on: an 8-way (or 2D freeform) strafe blendspace keyed on local velocity direction and speed. Character yaw is locked to the target. Unlocked locomotion uses forward-only run with turn-in-place or a lean additive.
- Guard: an upper-body layered blend (spine upward) with about 0.1 s in and out, so the player can walk or strafe with the shield raised. Souls guard walking is slower (guard locomotion speed about 50–60% of run).
- Hit reactions on the player during attacks: an additive flinch on the upper body for light hits that don't interrupt (hyperarmor). A full-body montage for staggers.
- Foot IK: two-bone leg IK plus pelvis offset on slopes and stairs. Turn it off or reduce it during rolls and attacks to avoid popping. This is cosmetic, but it adds groundedness and therefore perceived weight.

### Gaps
- No primary sources with measured blend durations for Dark Souls, Elden Ring, Sekiro, Bloodborne, or Lies of P, or with published AAA blend-time conventions. The God of War "Evolving Combat" GDC 2019 talk might cover this, but its contents were not accessible in text form.

---

## 4. Camera: orbit defaults, lock-on framing, target switching, sensitivity, pain points

### Takeaway
No official FromSoft camera numbers were found. Community mods show that Elden Ring has separate free and lock-on camera distances, an FOV setting, and camera follow-lag. Players widely consider the defaults too cramped for large bosses. Lock-on cameras commonly "look at" a player+target group while following behind the player. The biggest known pain point is losing large or fast targets, and the player, off-frame.

### Cited Findings
- Elden Ring lock-on behavior was analyzed as weighing angle from the crosshair, whether the target is in view, and distance, with "Distance from the Crosshair measured in radians". The analysis frames lock-on as a friction problem. — [UX Collective: Improving Elden Ring's lock-on](https://uxdesign.cc/improving-elden-rings-lock-on-experience-3207035bea28) (page returned 403 to my fetch; details come from the search snippet)
- The Elden Ring "Adjust Camera Distance" mod offers separate distance settings for free and lock-on modes, an FoV multiplier, and control over how far the camera lags behind while moving. Users called the default "too cramped". — [Nexus Mods: Elden Ring mod 118](https://nexusmods.com/eldenring/mods/118?tab=posts)
- A Nexus mod notes that the lock-on camera fails to keep large enemies or groups of enemies in sight. — [Nexus Mods: Elden Ring mod 2498](https://nexusmods.com/eldenring/mods/2498)
- Player complaints about the boss lock-on camera (for example, "Bayle would be an amazing fight if the camera wasn't so bad"). — [Steam discussion](https://steamcommunity.com/app/1245620/discussions/0/4343240481093057874) (anecdotal)
- Elden Ring default: R3 / right-stick press = lock-on / remove target / reset camera. On keyboard and mouse, lock-on and camera reset are on Q or the middle mouse button. — [Game8 controls](https://game8.co/games/Elden-Ring/archives/351883); [Vulkk controls list](https://vulkk.com/2022/02/26/elden-ring-pc-and-console-controls-guide-and-lists/); [Samurai Gamers SotE controls](https://samurai-gamers.com/elden-ring/game-controls-39/)
- Souls-style lock-on in Cinemachine: put the player and target in a target group and use the group as LookAt with the player as Follow. In CM2 terms that means a Transposer plus GroupComposer; in CM3 it means Follow plus Rotation Composer. Users report that the group composer may fail to keep both in frame while the player moves, so it needs tuning. The design goal stated: the camera "look[s] at the target while staying behind the player". Unity ships an official "Lock-on Target" sample in Cinemachine 3.1. — [Unity forum: Dark Souls-style target lock with Cinemachine](https://discussions.unity.com/t/best-way-to-do-dark-souls-style-target-lock-using-cinemachine/727022); [Unity forum: ThirdPerson cam lock enemy](https://discussions.unity.com/t/thirdperson-cam-lock-enemy/758927); [Cinemachine 3.1 samples](https://docs.unity3d.com/Packages/com.unity.cinemachine@3.1/manual/samples-tutorials.html)
- John Nesky (Journey camera designer), "50 Game Camera Mistakes", GDC 2014: dynamic third-person cameras are the hardest to design. If the player wants to turn the camera one way, the camera must turn that way, or players get frustrated (do not fight player input with auto-rotation). — [Game Developer coverage](https://gamedeveloper.com/design/video-50-common-game-camera-mistakes----and-how-to-fix-them); [GDC Vault](https://gdcvault.com/play/1020460/50-Camera)
- God of War (2018) moved from the series' pulled-back spectacle camera to a close, player-controlled third-person camera. Combat was reworked for it, including off-screen threat handling, and lock-on was added late in development because of player demand. — [Game Developer GDC 2019 preview](https://gamedeveloper.com/design/see-how-i-god-of-war-i-s-combat-evolved-to-match-its-new-camera-system-at-gdc-); [GDC Vault: Evolving Combat in God of War](https://gdcvault.com/play/1026423/Evolving-Combat-in-God-of); [PlayStation Blog developer commentary](https://blog.playstation.com/?p=370399)
- Unreal's third-person template places the camera "at a fixed distance behind and slightly above" the character on a spring arm (TargetArmLength settable at runtime). — [Epic: Third Person template](https://dev.epicgames.com/documentation/en-us/unreal-engine/third-person-template-in-unreal-engine); [UE forum: edit 3P camera](https://forums.unrealengine.com/t/can-you-edit-the-camera-for-the-third-person-template/553)

### Inferences
- Free camera **[estimate]**: about 3.5–4.5 m boom, pivot at about 1.5–1.7 m (shoulder or neck height for a 1.8 m character), slight right-shoulder offset of 0–0.3 m (Souls cameras are essentially centered), vertical FOV 55–65° (≈ 85–95° horizontal at 16:9). Position lag about 0.05–0.15 s, minimal or no rotation lag so player input is direct. Collision via sphere-cast with a probe radius of about 0.2–0.3 m. Snap in instantly on collision and ease back out over about 0.3–0.5 s.
- Lock-on camera **[estimate]**: yaw to keep the target in the center-third of the screen. Pitch to frame the target's chest (for tall bosses, bias the aim point down toward the player, or pull the boom back as the target's height grows). Interpolate rotation about 5–10× per second (critically damped). Add about 0.5–1.0 m of extra boom distance for large targets. Break lock automatically beyond about 20–25 m or after the target has been out of line of sight for about 1–2 s.
- Target switching **[estimate]**: a right-stick flick passing a 0.5–0.7 magnitude threshold selects the nearest candidate in screen space in that direction. Require the stick to return below about 0.3 before the next switch (hysteresis), with a 0.15–0.25 s cooldown.
- Gamepad look **[estimate]**: max yaw rate about 180–270 deg/s, pitch about 120–180 deg/s, with a nonlinear response (power 1.5–2) and a short ramp-up acceleration (0.1–0.2 s) at full deflection. Clamp pitch to about −40° (looking down) and +60° (looking up).
- The "camera is the worst enemy" problem has two parts: (a) the target is too large or fast for the lock-on look-at, and (b) the boom is too short in tight arenas. Fixes: a target-size-aware boom, framing that aims at a player+target midpoint, and letting the player break lock easily.

### Gaps
- No confirmed default FOV or boom distance for any FromSoft title, Lies of P, or the UE5 template (TargetArmLength 400 cm is often quoted but was not confirmed here).
- The UX Collective lock-on article could not be fetched in full (HTTP 403).
- No sourced data on FromSoft right-stick target-switch thresholds or camera acceleration curves.

---

## 5. Hit feedback ("juice"): hitstop, shake, rumble, VFX, sound, reactions

### Takeaway
Hitstop is the core tool. Sakurai's model: freeze both attacker and victim, scale the freeze with damage, and cap it. During the freeze, shake the victim with decaying amplitude (horizontal when grounded, vertical when airborne) and keep the attacker drifting slightly. Practical durations run from about 2 frames (≈33 ms) for light hits to about 12 frames (≈200 ms) for parries and heavy hits. More than about 20 frames starts to read as a bug. One UE5 recipe uses 0.07 s victim-only freeze at 5% time dilation plus a 0.15 s pitch-only camera shake.

### Cited Findings
- **Sakurai / Smash**: attacker and victim freeze for the same duration. Stronger hits freeze longer. Hitstop has a cap that it "will never exceed... regardless of damage" (needed for the Hammer and Final Smashes). He limited hitstop in multiplayer because a third player can act during the freeze. — [Source Gaming translation, Famitsu vol. 490](https://sourcegaming.info/2015/11/11/thoughts-on-hitstop-sakurais-famitsu-column-vol-490-1/)
- Smash hitlag caps: **20 frames in Melee; 30 frames from Brawl onward** (20 for the victim if crouch-cancelling). Hitlag scales with damage. — [SSBWiki: Hitlag](https://ssbwiki.com/Hitlag)
- Sakurai's per-attack modifiers: Marth's sword tip gets extra hitstop and the edge less. Projectiles get less. Electric attacks get more. Ryu's hitstop was raised but stays below Street Fighter II levels. — [Source Gaming](https://sourcegaming.info/2015/11/11/thoughts-on-hitstop-sakurais-famitsu-column-vol-490-1/)
- **Sakurai's eight hitstop techniques** (Masahiro Sakurai on Creating Games, Dec 2022): (1) shake the victim more strongly; (2) keep hitboxes and hurtboxes stable during the freeze (shake only the visual); (3) shake horizontally when grounded and vertically when airborne (vertical shake on the ground clips feet); (4) taper the shake over the freeze, with decay computed from the total freeze frames; (5) adjust freeze length per attack; (6) interpolate into the damage pose (4-frame transition); (7) keep the attacker moving slightly, drifting at a very small speed (can be disabled per move); (8) scale shake amplitude with camera distance so it stays visible. — [Nintendo Wire summary](https://nintendowire.com/news/2022/12/12/this-week-in-sakurai-12-5-12-11-fine-tuning-hit-stop-and-cheating-the-system/); [Source Gaming](https://sourcegaming.info/2015/11/11/thoughts-on-hitstop-sakurais-famitsu-column-vol-490-1/); [GoNintendo](https://www.gonintendo.com/contents/13581-sakurai-s-latest-game-dev-video-features-8-hit-stop-techniques); video: [YouTube "Eight hit stop techniques"](https://www.youtube.com/watch?v=tycbMSjDDLg)
- Fighting-game convention reported in search results: light about 9, medium about 11, heavy about 13 frames of hitstop "in most games". This is likely from a Touhou Hisoutensoku attack-level wiki, so it is fighting-game-specific. — [Hisouten wiki: Attack levels](https://hisouten.koumakan.jp/wiki/Attack_levels) (attribution from search snippet; treat as approximate)
- Game-feel blog guidance: about 2 frames of freeze for a light jab and about 12 frames for a perfect parry; "beyond 20 frames starts to feel like a bug". If every attack freezes for the same duration, hitstop stops communicating weight, so scale it with attack weight. Simple implementation: set global time scale to about 0, then restore it, timing the wait in *real* (unscaled) time. More refined: freeze only the involved objects. — [gamejuice: hit-stop frame trick](https://gamejuice.pages.dev/articles/hit-stop-frame-trick) and [gamineai: hitstop/smear/impact timing (2026)](https://gamineai.com/blog/pixel-art-combat-fx-hitstop-smear-frames-impact-timing-2026) (low-authority blogs; the search snippet did not say which of the two each number came from)
- **Concrete UE5 recipe** (uhiyama-lab): hitstop 0.07 s (suggested alternative 0.04 s) applied as victim-only Custom Time Dilation = 0.05, with Global Time Dilation kept at 1 and the attacker not frozen. Camera shake `CS_HitFeedback`: duration 0.15 s, blend in 0.02 s, blend out 0.08 s, pitch amplitude 1.0 at frequency 25, all other axes 0, play scale 0.5 (suggested 0.25). Knockback: horizontal 600 cm/s (suggested 300), vertical 150 cm/s, direction = normalized attacker→victim. Implementation pitfalls: save and restore the victim's previous dilation rather than forcing it to 1; use a bHitStopActive guard against re-entry; keep the timer duration above 0; fire juice only after damage is accepted. — [uhiyama-lab: Making Hits Feel Good in UE5](https://uhiyama-lab.com/en/notes/ue/game-feel-hit-feedback/)
- Companion Unity article on the same model: "the world freezes for a split second" on impact, plus flash, shake, and sound. — [uhiyama-lab Unity game-feel primer](https://uhiyama-lab.com/en/notes/unity/unity-game-feel-hit-feedback/)
- **Vlambeer / Jan Willem Nijman, "The Art of Screenshake"** (2013): turns a dull shooter into a punchy one through about 30 small tweaks, including screenshake, hit pause, camera kick, bigger effects, and permanence (debris, smoke). Nuclear Throne example: a bullet at 16 px/frame with 0–4° random spread, plus camera kickback in the firing direction. — [Game Developer: Vlambeer co-founder shares advice](https://gamedeveloper.com/design/vlambeer-co-founder-shares-advice-on-building-better-action-games); [Kenney: must-see videos](https://kenney.nl/learn/must-see-videos-for-indie-developers)
- Hitstop is a felt and noticed feature in modern action games. PC Gamer argued Monster Hunter Wilds "needs its hitstop back" (reduced versus earlier entries). Obsidian's Avowed combat designer was highlighted for hitstop animation work. Some Space Marine 2 players ask for a toggle to disable melee hit stop, which shows it can annoy players when overused. — [PC Gamer: MH Wilds hitstop](https://www.pcgamer.com/games/rpg/capcom-if-youre-listening-monster-hunter-wilds-needs-its-hitstop-back) (article body not retrievable; headline only); [PC Gamer: Avowed hitstop](https://www.pcgamer.com/games/rpg/if-youve-been-worried-about-avowed-not-looking-punchy-enough-obsidians-combat-designer-has-a-hitstop-animation-superpower-that-might-reassure-you); [Space Marine 2 community idea](https://community.focus-entmt.com/focus-entertainment/space-marine-2/ideas/7565-add-in-game-setting-to-disable-hit-stop-effect)
- **Ghost of Tsushima** (Sucker Punch): heavy attacks were given stagger damage so players can break defenses and stay aggressive, and stagger time varies by enemy type. Design was built around human reaction time: Chris Zimmerman cites about 0.3 s for visual-stimulus response. — [PlayStation Blog: Honoring the blade](https://blog.playstation.com/?p=344024); [PlayStation Blog: Mastering the katana](https://blog.playstation.com/?p=332432); [Push Square](https://www.pushsquare.com/news/2020/06/ghost_of_tsushimas_katana_combat_influenced_by_real_world_reaction_speeds); [GDC Vault: Master of the Katana](https://gdcvault.com/play/1027019/Master-of-the-Katana-Melee)
- Dark Souls 3 enemy attacks broken into phases (anticipation/wind-up → strike → end pose → "Return" to idle). The return phase is the player's "Window of Opportunity". — [Game Developer: Anatomy of an Enemy Attack in Dark Souls 3](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)

### Inferences
- FromSoft games use comparatively *short* hitstop compared with character-action or fighting games. The impact reads mainly through the victim's flinch animation, blood or spark VFX, and heavy sound, with a very brief freeze on the weapon. Sekiro adds strong spark-and-clang feedback on deflects. This comes from play observation, not a sourced measurement. **[estimate]**
- Suggested split: light hit 2–4 frames (33–67 ms), heavy hit 5–8 frames (83–133 ms), charged heavy or riposte or backstab 8–12 frames (133–200 ms), perfect parry or deflect 6–12 frames on both. Freeze the victim fully. Freeze the attacker to about 0–10% speed (Sakurai's "slight drift"). Hard cap 20 frames (333 ms). **[estimate, informed by Sakurai and the blogs above]**
- Camera shake: short (0.1–0.2 s), mostly pitch or position impulse, directional (along the hit vector), amplitude scaled with damage tier. Keep it off or tiny on light hits so it doesn't become noise. **[estimate; the UE recipe above gives a concrete baseline]**
- Rumble: a short high-frequency pulse on light hits (about 50–80 ms) and a low-frequency pulse on heavy hits, guard breaks, and taking damage (about 120–250 ms). Start rumble at the hitstop start. **[estimate. No source found.]**
- Sound layering: a weapon swing "whoosh" (on swing), an impact layer per surface type (flesh, armor, shield), a body or grunt layer, and a sweetener (low thump) on heavy hits. Trigger impact audio on the hitstop frame, not after it. **[estimate]**
- Weapon trails: show only during active frames. They help players read hitbox timing and arc. **[estimate]**

### Gaps
- No measured hitstop values for Dark Souls, Elden Ring, Bloodborne, Sekiro, or Lies of P.
- "Juice it or Lose it" (Jonasson & Purho, GDC Europe 2012) and the God of War 2018 combat talk were not retrieved in text form. No numbers from them are included.
- No sourced rumble timings or intensities.
- Hollow Knight and Hades numbers were not found.

---

## 6. Input: gamepad layout conventions, dead zones and response curves, keyboard and mouse

### Takeaway
The modern Souls layout puts attacks on the right shoulders, guard and skill on the left shoulders, roll/backstep/dash (hold to sprint) on the right face-bottom-right button, and lock-on on R3. Use a *scaled radial* dead zone (inner about 0.1–0.2, outer about 0.9–0.95) followed by a nonlinear response curve. Elden Ring's keyboard-and-mouse port is a frequent target of criticism.

### Cited Findings
- Elden Ring gamepad: R1/RB light attack, R2/RT heavy attack, L1/LB guard (left-hand armament), L2/LT skill (sources conflict on Xbox LB/LT; most match PlayStation L1 guard / L2 skill). R3 lock-on/reset camera. Triangle (or Y) + R1 to two-hand. — [Game8 controls](https://game8.co/games/Elden-Ring/archives/351883); [Fextralife controls](https://eldenring.wiki.fextralife.com/Controls); [Vulkk](https://vulkk.com/2022/02/26/elden-ring-pc-and-console-controls-guide-and-lists/); conflicting: [Charlie Intel](https://www.charlieintel.com/games/elden-ring-controller-settings-playstation-xbox-binds-162927/)
- Dodge, backstep, and dash share one button (Circle/B on gamepad, Space on keyboard). Tap = roll, or backstep with no direction. Hold = dash. Nightreign also lists Dash on B/Circle. — [gamerguides KB+M](https://gamerguides.com/elden-ring/guide/gameplay/tips-and-tricks/how-to-optimise-controls-for-keyboard-and-mouse); [Prima: Nightreign controls](https://primagames.com/tips/elden-ring-nightreign-complete-controls)
- Elden Ring keyboard and mouse: left click = attack, Shift+Left click = strong attack, Alt = walk, Q or middle mouse = lock-on. PC Gamer called the KB+M controls "half-assed". — [Gamepressure keybinds](https://www.gamepressure.com/elden-ring/keybinds/z4f617); [Samurai Gamers](https://samurai-gamers.com/elden-ring/game-controls-39/); [PC Gamer](https://www.pcgamer.com/elden-ring-pc-keyboard-mouse-controls)
- **Dead zones** (Josh Sutphin, "Doing Thumbstick Dead Zones Right"): an axial dead zone (per axis) causes cardinal-direction snapping. A radial dead zone (on vector magnitude) fixes that but leaves a discontinuity. A **scaled radial** dead zone remaps `magnitude = (magnitude − deadzone) / (1 − deadzone)`, keeping full precision and no jump. — [Game Developer: Doing thumbstick dead zones right](https://www.gamedeveloper.com/disciplines/doing-thumbstick-dead-zones-right)
- INVERSUS (Ryan Juckett): use both inner and outer radial dead zones. Use vendor-recommended inner values as a start and test across many worn controllers, because wear enlarges and offsets the rest position. The outer dead zone is needed because worn sticks don't reach magnitude 1 on diagonals, which slows radially driven characters. Use per-controller magnitude remaps (cubic spline to match the Xbox 360 feel) and a game-specific sensitivity curve that "starts low and rises". — [Game Developer: Interpreting analog sticks in INVERSUS](https://gamedeveloper.com/design/interpreting-analog-sticks-in-inversus)
- Apply a nonlinear curve (for example, squaring) after the dead zone for movement and camera, since a linear response is rarely ideal. — [Bradshaw gist](https://gist.github.com/Bradshaw/24553c2a82543f2016dc52e88d2202a8)

### Inferences
- Defaults **[estimate]**: inner dead zone 0.15 (movement) and 0.12 (camera), outer 0.95, scaled radial. Movement uses linear magnitude after the dead zone, since the walk/run threshold does the work. Camera uses exponent about 1.8–2.0.
- Input buffering is a big part of Souls-like responsiveness. Buffer the most recent attack or roll press for about 0.15–0.3 s so it fires at the next cancel window. The source games appear to have a fairly generous buffer, which is part of why they feel "sticky but fair". **[estimate]**
- Roll on button *release* (Souls convention when roll and sprint share a button) adds roughly one press-duration of latency. Mitigate it by firing the roll on press if no hold is possible (for example, when stamina is too low to sprint), or by using a short hold threshold of about 0.2–0.25 s. **[estimate]**

### Gaps
- No sourced FromSoft dead-zone values, camera sensitivity curves, or input buffer lengths.

---

## 7. "Floaty/unresponsive" vs "weighty but responsive": heuristics

### Takeaway
Weight comes from *commitment and impact*: wind-ups, recoveries, stamina, hitstop, reactions, sound. Responsiveness comes from *immediacy of acknowledgement*: the first frame of response, buffered inputs, and quick locomotion turning. Keep these separate. Never make the basic act of moving or starting an action slow in order to feel heavy.

### Cited Findings
- Hitstop must vary with attack weight or it stops communicating weight. — [gamejuice](https://gamejuice.pages.dev/articles/hit-stop-frame-trick) / [gamineai](https://gamineai.com/blog/pixel-art-combat-fx-hitstop-smear-frames-impact-timing-2026) (low-authority)
- Sakurai: hitstop plus victim vibration, a pose interpolated over 4 frames, and slight attacker drift together make "each hit feel stronger". — [Source Gaming](https://sourcegaming.info/2015/11/11/thoughts-on-hitstop-sakurais-famitsu-column-vol-490-1/)
- The camera must obey the player's turn input. Fighting it causes frustration. — [Game Developer on Nesky](https://gamedeveloper.com/design/video-50-common-game-camera-mistakes----and-how-to-fix-them)
- Enemy attacks have readable wind-ups (tells) and a recovery "window of opportunity". Most enemies stay frozen briefly after attacking. — [Game Developer DS3 anatomy](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3); [GamerGuides DS2 wind-up](https://gamerguides.com/dark-souls-2/guide/beginners-guide/combat-101/attack-wind-up-and-cool-down-times-)
- Visual reaction time is about 0.3 s (Sucker Punch). Telegraphs shorter than that cannot be reacted to, only predicted. — [Push Square](https://www.pushsquare.com/news/2020/06/ghost_of_tsushimas_katana_combat_influenced_by_real_world_reaction_speeds)
- Vlambeer: many small cumulative feedback tweaks (shake, pause, kick, permanence) turn a dull game into a punchy one. — [Game Developer](https://gamedeveloper.com/design/vlambeer-co-founder-shares-advice-on-building-better-action-games)

### Inferences (practical heuristics, **[estimate]** unless cited above)
- **Floaty symptoms**: low acceleration with long slide-to-stop. Character turns slowly in free movement. Long blends into attacks. No hitstop. Sound arrives late. Camera has heavy rotation lag. Attacks have no forward root motion (feet slide). Hits don't change the victim's pose.
- **Weighty-but-responsive recipe**:
  1. The first frame of a reaction to input arrives within 1–3 frames (≤50 ms): an anticipation pose, sound, or camera nudge.
  2. Locomotion reaches top speed in about 0.15–0.25 s and stops in about 0.1–0.2 s. Free-movement turn is near-instant (about 720+ deg/s, or a smooth-time of about 0.08–0.12 s).
  3. Attacks commit: rotation can be adjusted for about the first 3–6 frames (0.05–0.1 s), then locks. Wind-up is long enough to read (0.25–0.6 s for heavies). Recovery is cancelable into roll only after the active frames.
  4. Root motion moves the body forward on swings (a lunge of about 0.5–1.5 m) so the body "throws" its mass.
  5. Impact stack on hit: hitstop (scaled by tier), victim shake plus flinch, spark or blood VFX, a layered impact SFX, a small directional camera shake, and rumble, all on the same frame.
  6. Input buffering plus generous cancel windows make the commitment feel fair instead of laggy.
  7. Stamina gates the spamming. Don't slow the actions themselves to limit spam.
- Anything exposed as a tunable should be a data value (curve or asset), not code, so designers can iterate quickly.

### Gaps
- No controlled studies measuring perceived "weight" against specific parameter values were found. These heuristics are a synthesis.

---

## Tuning starting points for a prototype

All values are **starting points to tune by playtesting**. Values marked "src" are taken directly from a cited source above. Everything else is an **[estimate]** synthesized from those sources and genre convention. Units: metres, seconds, degrees. 60 fps frames.

### Locomotion (capsule-driven, not root motion)
| Parameter | Value | Note |
|---|---|---|
| Walk speed (stick < 0.5 or walk toggle) | 1.6–2.0 m/s | Unity default jog 2.0 m/s (src) |
| Run speed | 4.0–4.5 m/s | estimate |
| Sprint speed (hold dodge button) | 5.5–6.5 m/s | Unity sprint 5.335 m/s (src). About 1.4× run |
| Walk/run stick threshold | 0.5 (after dead zone) | estimate |
| Acceleration to run | 0.15–0.25 s to full speed (≈ 20 m/s²) | Unity SpeedChangeRate 10 (src) |
| Deceleration | 0.1–0.15 s to stop (≈ 30–40 m/s²) | estimate |
| Free-move turn | smooth-time 0.08–0.12 s, or 720–1080 deg/s | Unity RotationSmoothTime 0.12 (src) |
| Lock-on strafe speed | 0.8× run (≈3.5 m/s). Yaw locked to target | estimate |
| Guard-up walk speed | 0.5–0.6× run | estimate |
| Turn while attacking | free for frames 0–4 (≈0.07 s), then ≤90 deg/s or locked | estimate |
| Gravity | 20–25 m/s² (heavier than 9.81 for snappier falls) | estimate |

### Root motion and actions
| Parameter | Value | Note |
|---|---|---|
| Attack lunge (authored root motion) | light 0.5–1.0 m, heavy 1.0–2.0 m | estimate |
| Magnetism/warp | only in wind-up. Target within 4 m and 60° cone. Max added translation ±1.2 m. Face target over 0.1 s | UE Motion Warping Skew Warp + Facing rotation (src for tool) |
| Roll distance (light / medium / heavy load) | ≈3.5 / 3.0 / 2.4 m (scale one roll's root motion 1.0 / 0.85 / 0.7) | ratios estimate. Tiers ≤30%/≤70%/>70% (src) |
| Roll i-frames | ≈0.4 s (Elden Ring 13 frames at 30 fps ≈ 0.43 s, src) starting at about frame 2–3 | |
| Roll total duration | 0.6–0.8 s. Cancel to attack or roll after about 0.5 s | estimate |
| Backstep (no stick) | 1.2–1.5 m, i-frames about 0.2 s | estimate |
| Input buffer | 0.2 s (attack/roll) | estimate |
| Hold-to-sprint threshold on shared roll button | 0.2–0.25 s. Roll fires on release if shorter | estimate |

### Animation blending
| Transition | Blend | Note |
|---|---|---|
| Locomotion → attack/roll | 0–0.05 s (or 0.1 s inertialization) | estimate |
| Attack → next combo attack | 0.05–0.1 s at combo-window notify | estimate |
| Attack/roll recovery → locomotion | 0.15–0.25 s | estimate |
| Guard upper-body layer in/out | 0.1 s, spine-up mask | estimate |
| Hit flinch blend (during hitstop) | 4 frames (≈0.067 s) | Sakurai (src) |
| Lock-on strafing | 2D blendspace, 8 directions × (walk, run) | estimate |
| Foot IK | on during locomotion and idle. Off or faded (0.1 s) during roll and attack | estimate |

### Camera
| Parameter | Value | Note |
|---|---|---|
| Boom length (free) | 4.0 m (range 3.5–4.5) | estimate. Elden Ring default considered "cramped" by modders (src) |
| Pivot height | 1.6 m above feet (character ≈1.8 m) | estimate |
| Shoulder offset | 0–0.25 m right | estimate |
| Vertical FOV | 60° (≈ 91° horizontal at 16:9) | estimate |
| Position lag | 0.1 s (critically damped). No rotation lag on player input | Nesky: camera must obey input (src principle) |
| Collision | sphere probe 0.25 m. Instant pull-in, 0.4 s ease-out | estimate |
| Gamepad yaw / pitch max rate | 220 / 150 deg/s, curve exponent 1.8, ramp 0.15 s | estimate |
| Pitch clamp | −40° to +60° | estimate |
| Lock-on aim | look-at blend of target chest and player (target-group style), rotation interp speed ≈ 8/s | Cinemachine target group approach (src) |
| Lock-on extra boom for large targets | +0.5–1.5 m scaled by target height | estimate. Addresses large-enemy complaints (src) |
| Lock range / break | acquire ≤ 20 m. Break at > 25 m or after 1.5 s out of line of sight | estimate |
| Target switch flick | stick > 0.6, re-arm < 0.3, cooldown 0.2 s, pick nearest in screen-space direction | estimate |

### Hit feedback (per hit tier)
| Tier | Hitstop (victim) | Attacker | Camera shake | Rumble | Note |
|---|---|---|---|---|---|
| Light | 3 frames (≈50 ms) | 0–10% speed for same time | none or 0.1 s, very small | 60 ms high-freq, 0.3 | UE recipe 0.04–0.07 s (src) |
| Heavy | 6 frames (≈100 ms) | same | 0.15 s pitch impulse (UE recipe: amp 1.0, freq 25, scale 0.25–0.5) | 150 ms low-freq, 0.6 | src for shake values |
| Charged / riposte / backstab | 10 frames (≈167 ms) | same | 0.2 s, stronger | 200 ms, 0.8 | estimate |
| Parry / deflect | 8–12 frames (133–200 ms), both | both frozen | small, plus spark flash | 100 ms sharp | 12-frame parry (blog src) |
| Hard cap | 20 frames (333 ms) | | | | Melee cap 20 frames. ">20 feels like a bug" (src) |
| Player takes hit | 3–5 frames | | 0.15–0.25 s, directional | 200 ms low-freq | estimate |

Other hitstop and impact rules:
- Shake the victim visually during hitstop, not its hurtbox. Use horizontal shake when grounded and vertical when airborne, with amplitude decaying over the freeze and scaled with camera distance (Sakurai, src). A good starting amplitude is about 2–4 cm. **[estimate]**
- Implement the freeze as per-actor time dilation (victim about 0.0–0.05, attacker about 0.05–0.1), not global time scale, so other enemies, VFX, and UI keep running. Time the freeze in real time (src: UE and blog recipes).
- On the hit frame, fire together: hitstop, flinch (additive for light hits, full montage for stagger), spark or blood VFX at the contact point oriented along the blade velocity, layered impact SFX (impact + body + low sweetener on heavy hits), camera shake, and rumble.
- Knockback on non-staggering hits: about 3 m/s horizontal (UE recipe suggests 300 cm/s, src). On staggers, use root-motion hit reactions instead of physics impulses.

### Input
| Parameter | Value |
|---|---|
| Layout | RB light, RT heavy, LB guard, LT parry/skill, B/Circle roll (tap) and sprint (hold), A/Cross interact/jump, R3 lock-on, Y/Triangle (+RB) two-hand/use item (Elden Ring conventions, src) |
| KB+M | LMB light, Shift+LMB or RMB heavy, Space roll/sprint, Q or MMB lock-on, Alt walk toggle (src). Consider a dedicated RMB for guard |
| Dead zone | scaled radial. Inner 0.15 (move) / 0.12 (look), outer 0.95 (Sutphin/INVERSUS method, src. Values are estimates) |
| Look response curve | power 1.8–2.0 after the dead zone (src recommends nonlinear, value estimate) |
