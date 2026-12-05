# SFX/VFX for Souls-like melee feel, and how to build them in Godot 4.7

Context for the writer: the prototype already has generated placeholder impact sounds (noise crack + thump, pitch per hit type), CPUParticles3D sparks (`scripts/combat/hit_feedback.gd`, BoxMesh particles, lifetime 0.22 s, 70° spread), camera shake, per-actor hitstop and pad rumble, with values in `data/tuning/feedback_tuning.tres`. `project.godot` sets no `rendering_method`, so the project runs on the default Forward+ renderer (checked locally), which matters for particle trails and Compositor effects below.

Source quality: FromSoftware has published almost nothing on its combat audio or VFX pipeline. Searches for Sekiro and Elden Ring sound design interviews returned only general Miyazaki interviews, plus audio interviews for other sword games (Ghost of Tsushima, Onimusha). The layering and randomisation rules below come from general sound-design guides and engine docs, not from FromSoftware.

## 1. SFX: which sounds, how they are layered, when they fire, randomisation, voice limiting, spatialisation

### Takeaway
Build each impact from 3–4 layers that start at the same instant: a bright transient (mostly above 1 kHz), a mid "body" that tells the material (metal ring or flesh thud), an optional falling sub, and a short tail of a few hundred ms. Vary each sound with several takes plus about ±10% pitch (about ±1.6 semitones), and never play the same take twice in a row. Hits fire on the hit-detection frame, never on an animation guess. Use one polyphonic 3D player per actor with a low-pass on distance.

### Cited Findings
- Common layering splits a weapon hit into a sharp transient, a body for weight, low-end support and a tail. A body with no transient feels muffled; a transient with no body feels "thin and toy-like". — [Violet Recording: weapon sounds](https://violetrecording.com/how-to-design-weapon-sounds/); [Morphic: how to layer SFX](https://morphic.com/resources/how-to/how-to-layer-sound-effects)
- Layer specs from one impact guide:
  - Transient: a short, bright burst mostly above 1 kHz, with its own tail trimmed off.
  - Body: a mid-range tom, kick, metallic resonance or synth hit. Two body layers both centred around 200 Hz cancel and muddy each other.
  - Sub: a sine around 30–60 Hz falling in pitch over 200–400 ms.
  - Tail: reverb on the body, with the sub kept dry.
  - High-pass below about 25 Hz and avoid going below about 30 Hz, because laptops and small speakers can't reproduce it.
  - Game impacts that fire "dozens of times" should trim tails to a few hundred ms. Trailer hits ring for 800 ms or more.
  - All layers trigger on the same downbeat. A reversed lead-in is trimmed so its peak lands just before the transient.
  — [Violet Recording: how to make impact sounds](https://violetrecording.com/how-to-make-impact-sounds/)
- For a sword, the body layer is a metallic ring: the layer that identifies the material. Small timing shifts between transient and body change how big and punchy the hit sounds. Keep the dry hit separate from the environmental tail so the engine can add level reverb. — [Violet Recording: weapon sounds](https://violetrecording.com/how-to-design-weapon-sounds/); [Splice: weapon sound for games](https://splice.com/blog/?p=16617)
- Commercial sword packs usually ship impact variants by surface (metal, flesh, stone), plus whooshes and sheathe/draw sounds. That is a practical list of the sound categories a melee game needs. — [Unity Asset Store: physical combat SFX](https://assetstore.unity.com/packages/audio/sound-fx/physical-combat-sound-effects-217061)
- Pitch randomisation: one games-school write-up treats ±0.1 of the pitch multiplier (0.9–1.1) as the "industry standard" and calls 0.5–1.5 too much. Pair pitch with volume variation and multiple recorded takes, and never play the same take twice in a row. Single student source, so treat it as a starting point. — [Uppsala Univ. game design blog: pitch variation](https://babel.speldesign.uu.se/2018/03/01/2018-03-01-maximizing-your-audio-budget-using-pitch-variation/); [Game Developer: The power of pitch shifting](https://gamedeveloper.com/audio/the-power-of-pitch-shifting)
- If a clip is longer than the footstep interval, the next step can cut it off. — [Unity discussions: footstep pitch](https://discussions.unity.com/t/foot-step-audio-randomize-pitch/26725)
- Sekiro deflect readability, community evidence only and contested:
  - Players use deflect pitch plus spark brightness as a cue. A "higher pitched sound and brighter spark" when your own swing is deflected warns that the enemy will counter.
  - One player claims a perfect deflect gives a larger gold spark and a "clearer" clang, while a mistimed one gives a "duller klang" and a smaller spark, the same as a normal block.
  - Other players dispute that the gold spark depends on timing at all, and no systematic test exists.
  — [r/Sekiro thread (mirror)](https://lr.sudovanilla.org/r/Sekiro/comments/b9hlhu/lesser_known_aspect_of_the_deflect_system); [Steam discussion](https://steamcommunity.com/app/814380/discussions/0/1652169858542412174)
- Blocking in Sekiro costs more posture than a normal deflect. The gameplay reward, not only the audio-visual cue, is what separates the two. — [Fextralife Sekiro wiki: Deflection](https://sekiroshadowsdietwice.wiki.fextralife.com/Deflection)
- Other sword games record real blades for clash and draw sounds:
  - Ghost of Tsushima had custom katana and wakizashi made for sheathing and blade sounds.
  - Onimusha: Way of the Sword's audio director had a katana specially forged for a "raw, rough" clash sound.
  — [GameSpot: Ghost of Tsushima sound team](https://www.gamespot.com/articles/ghost-of-tsushima-sound-team-breaks-down-the-games/1100-6480186/); [PC Gamer: Onimusha blade SFX](https://www.pcgamer.com/games/action/a-special-weapon-was-forged-to-create-onimusha-way-of-the-swords-brutal-blade-sound-effects-we-wanted-that-very-raw-kind-of-rough-feel/)
- Godot `AudioStreamPlayer3D`:
  - Defaults: `max_polyphony = 1` (a new sound cuts off the oldest), `unit_size = 10`, `max_db = 3`, `max_distance = 0` (disabled), inverse-distance attenuation.
  - Distance low-pass: `attenuation_filter_cutoff_hz = 5000` and `attenuation_filter_db = -24` muffle distant sounds; a cutoff of 20500 disables it.
  - Also has `panning_strength`, optional `emission_angle`, and `doppler_tracking` (off by default).
  — [Godot docs: AudioStreamPlayer3D](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html)

### Inferences
- **Sound list for this prototype**, by priority (P1 first). Each entry gives the trigger, the layers, and the randomisation. "Pitch ±x%" means `random_pitch` = 1 + x.
  1. **Hit flesh** (P1). Fires on the HitEvent frame, which the existing `HitFeedback.play` already uses. Layers:
     - transient: the cloth/leather slap or crack the prototype already generates;
     - body: a wet thud (meat or cabbage foley);
     - sub: only on heavies;
     - tail: ≤300 ms.
     Pitch ±6–10%, volume ±2 dB, 4–6 takes. Heavies are pitched down (the prototype does this already) and get a longer body.
  2. **Hit armour/metal** (P2, only once armoured enemies exist). Same timing. The body is a metallic clank.
  3. **Block clang** (P1). On a BLOCKED result. The body is a dull, low metal thud with a short ring, plus a shield/wood layer if a shield is equipped. Pitch ±5%.
  4. **Deflect/parry ring** (P1). On a DEFLECTED result.
     - Brighter and higher than block, with a long, clean metallic ring of 400–800 ms.
     - Pitch ±3% only: keep it recognisable, since players read it as a signal (Sekiro evidence above).
     - It should be the loudest, most distinct sound in the game. Optionally duck everything else briefly (see Q5).
  5. **Guard break** (P1). On GUARD_BREAK. Clang plus a low boom/whomp plus a rattle or debris tail.
     - Optionally a short reversed swell (~100–150 ms) before it, if the break is predictable.
     - One take is fine because it is rare. Pitch ±3%.
  6. **Swing whooshes** (P1).
     - Fire from the ActionData timing at the start of the active window, peaking at the blade's fastest frame. The repo's `--sweep` already prints blade tip speed, so the whoosh peak can be lined up with that frame.
     - Size by weight: light swings are short (≈150–250 ms) and higher-pitched; heavy swings are long (≈300–500 ms), lower and with more air.
     - Pitch ±8%. 3–4 takes per weight class.
     - Skip or duck the whoosh if the hit lands within ~50 ms, so the whoosh tail doesn't smear the impact.
  7. **Footsteps by surface** (P2).
     - Fire on animation foot contacts. Use the foot-plant data `StrafeBlend.foot_speed` already fits, or a Call Method track (see Q4).
     - One `AudioStreamRandomizer` per surface: 6–10 takes, pitch ±5–8%, volume ±2–3 dB.
     - Sprint gets heavier takes. Detect the surface from collider metadata or physics material under a ray.
  8. **Roll/cloth** (P2). A cloth swish at roll start, a body thump on ground contact, then a gear/armour rattle. Backstep gets a smaller swish and a scuff.
  9. **Body fall** (P2). On enemy death and landing after a knockdown: a heavy thud plus an armour/gear rattle.
  10. **Heal/drink** (P3). Cork or flask at use start, a gulp mid-animation, then a soft chime/whoosh layer on the heal tick.
  11. **Death** (P2). A death vocal plus a body fall. For the player: a sting plus a low-pass sweep on the SFX bus.
  12. **Enemy vocal grunts** (P2):
      - effort grunts on attack wind-up (this also telegraphs the attack, as Souls games do);
      - pain grunts on hit, rate-limited to one per ~0.5–1 s per enemy so they don't machine-gun;
      - stagger and death vocals.
- **Spatialisation.**
  - Give each actor one `AudioStreamPlayer3D` per category (body/impacts, voice, feet) with `max_polyphony` 3–4.
  - For impacts at the contact point, use a pooled set of 3D players moved to `ev.position`.
  - The player's own sounds should be mostly centred (lower `panning_strength`, e.g. 0.3–0.5), because the camera sits behind them. Enemies get full panning.
  - Set `unit_size` to about 3–5 m for an arena-scale game. Keep the distance low-pass on.
- Keep the current procedural crack + thump as the transient and sub layers, and add a sampled CC0 body/tail layer on top. That keeps hit-type pitch control and adds material identity.

### Gaps
- No primary source from FromSoftware, or a GDC talk, gives Sekiro or Elden Ring combat-audio specifics (layer counts, tail lengths, deflect mix rules). The A Sound Effect Sekiro URL I tried returns 404, and no FromSoftware audio interview turned up.
- No authoritative source gives ms offsets between whoosh peak and impact, or exact voice-limit counts per category. The numbers above are inferences.
- I did not find whether the Sekiro "perfect deflect" spark/clang variant depends on timing. Community sources conflict.

## 2. Free / CC0 sound sources and procedural options (licences)

### Takeaway
Kenney packs and Freesound sounds filtered to CC0 can be committed to the repo. Sonniss GDC bundles are royalty-free for use in a game, but the files may not be redistributed as sound effects, so they belong in `assets/_private/`. OpenGameArt is per-asset (check each one). sfxr-style generators (jfxr explicitly) and Godot's own generator give sounds you own outright.

### Cited Findings
- Kenney "Impact Sounds": 130 assets, tagged impact/foley, licence CC0 1.0. — [Kenney: Impact Sounds](https://kenney.nl/assets/impact-sounds)
- Kenney "RPG Audio": 50 assets, tagged foley/rpg/footstep/weapon, licence CC0. — [Kenney: RPG Audio](https://kenney.nl/assets/rpg-audio)
- Freesound licences:
  - CC0: no conditions, but you can't claim authorship.
  - CC-BY: credit the creators.
  - CC-BY-NC: credit and no commercial use.
  - Sampling+: a legacy licence, retired by Creative Commons, roughly like BY-NC plus no commercial advertising.
  - The search page has a licence filter, including a "Free Cultural Works approved licenses" option (CC0 or CC-BY).
  — [Freesound FAQ](https://freesound.org/help/faq/)
- Sonniss GDC Game Audio Bundle licence, v2.0 effective 27 Aug 2026; files downloaded earlier fall under the version current at download:
  - Personal and commercial use, no attribution, unlimited projects.
  - Licensees "may not distribute, publish, sub-license or otherwise supply the sound effects as sound effects to any other person" without permission. Sharing within your own team is allowed, and finished projects may be shared and sold.
  - Using the sounds for AI training is prohibited.
  — [Sonniss GDC bundle licence](https://sonniss.com/gdc-bundle-license/); background coverage: [80.lv](https://80.lv/articles/the-gameaudiogdc-bundle-by-sonniss), [Bedroom Producers Blog, GDC 2026 bundle](https://bedroomproducersblog.com/2026/03/16/sonniss-gdc-2026-bundle/)
- Sfxr-family generators:
  - jfxr (BSD-licensed code) states that the sounds you make "are entirely yours to do with as you please, without any restrictions whatsoever".
  - The sfxr.js port is public domain (that covers the code).
  - jsfxr's npm listing shows no licence, so the status of its output isn't stated explicitly.
  — [jfxr (GitHub)](https://github.com/ttencate/jfxr); [sfxr.js README](https://app.unpkg.com/sfxr.js@1.0.0/files/README.md); [jsfxr on npm](https://www.npmjs.com/jsfxr)
- Other Godot-ecosystem free VFX (relevant to Q3): the REEBOO Stylized VFX free sample is on the Godot Asset Library. Its licence is not confirmed here. — [Godot Asset Library: REEBOO Stylized VFX Free Sample](https://godotengine.org/asset-library/asset/5561)

### Inferences
- **Licence handling in this repo** (matching the CLAUDE.md asset rules):
  - Commit Kenney and Freesound-CC0 files.
  - Put Sonniss files in `assets/_private/` (git-ignored), the same treatment as the Mixamo and RetroFleshed assets: they may be used in a built game, but committing raw WAVs to a repo others can clone amounts to redistributing them "as sound effects". If the repo is strictly private and single-team, the licence's "within your own team" clause may allow it, but that is a judgement call to flag to the user.
  - Freesound CC-BY can be used with a credits file, but prefer CC0 to keep things simple. Avoid NC and Sampling+.
  - Keep a `assets/audio/LICENSES.md`-style manifest (source URL + licence per file). This follows the existing practice in `docs/design/04-asset-notes.md`.
- Kenney Impact Sounds and RPG Audio likely cover footsteps, cloth/leather, metal clanks and generic impacts, which is enough for placeholder block, armour and foley layers. They likely lack strong flesh/gore and sword-ring layers; get those from Freesound CC0 searches (e.g. "sword clash", "metal ring", "punch", "cabbage stab") or Sonniss (kept private).
- Procedural sound in Godot:
  - The existing generated crack + thump already works this way. Godot's `AudioStreamGenerator` can synthesise more procedurally at runtime.
  - Simpler: bake jfxr/sfxr WAVs offline (e.g. a metallic "ring" from a square/sine with slow decay for the deflect) and commit them as owned assets.
  - Vocals (grunts) are the hardest category to source as CC0. Self-recording a few grunts is the realistic solo option.

### Gaps
- I could not open OpenGameArt's licence FAQ (HTTP 403). Its licence mix is not cited here, but per-asset licence checking is required there.
- The exact contents and formats of Kenney Impact Sounds and RPG Audio are not listed on their pages.
- Whether Sonniss's licence permits private (non-public) git repos is not stated explicitly.

## 3. VFX: trails, sparks vs blood, deflect flash, guard-break burst, dust, heal glow, decals; colour/size; how Sekiro deflects read

### Takeaway
Hit readability comes from colour-coding by outcome:
- flesh hit: dark red blood spray along the swing direction;
- block: small, dull orange/white sparks;
- deflect: a big, bright gold/white spark burst plus a brief flash at the contact point;
- guard break: a larger radial burst plus shake.

All of these are synchronised with the sound and hitstop. Sekiro's deflect is read through spark size and brightness together with clang pitch. Weapon trails are best built as a custom ribbon mesh sampled from two blade sockets each frame. Godot's GPU particle trails are emitter-motion trails and need Forward+/Mobile.

### Cited Findings
- Sekiro players read deflects from the bigger, brighter (gold) spark together with a clearer, higher clang. Whether this depends on timing quality or on the specific attack is disputed in the community, with no conclusive test. — [r/Sekiro thread (mirror)](https://lr.sudovanilla.org/r/Sekiro/comments/b9hlhu/lesser_known_aspect_of_the_deflect_system); [Steam discussion](https://steamcommunity.com/app/814380/discussions/0/1652169858542412174)
- "Juice it or Lose it" (Martin Jonasson & Petri Purho):
  - Iteratively layers particles, screen shake, sound and animation onto a Breakout game.
  - Technique lists from write-ups include trails, screen shake, screen colour/flash, chromatic aberration, shockwave, particles, death paint (persistent marks) and haptics.
  - Secondary sources; the video is the primary.
  — [GDC Vault: Juice It or Lose It](https://gdcvault.com/play/1016487/contactUs); [gamejuice write-up](https://gamejuice.pages.dev/articles/juice-it-or-lose-it-lessons)
- Counterpoint: Folmer Kelly's GDC talk "Don't Juice It or Lose It" argues that heavy polish can cost immersion. That matches the user's preference to avoid hit flashes. — [Game Developer: indies resist the urge to juice it](https://gamedeveloper.com/design/video-indies-resist-the-urge-to-juice-it-or-lose-it-)
- Ready-made Godot 4 sword VFX options:
  - EDGEFLUX Lite: an MIT-licensed melee VFX pack with a weapon-trail node, a slash arc and a hit effect, for Godot 4.4, using no textures. Seen in asset-library review state.
  - TrailRenderer (Hyrdaboo): Godot 4.2, sword preview image.
  - GPUTrail (celyk): GPU ribbon trail.
  - proton_trail / gm_trail (HungryProton): runtime 3D trail node.
  - "Godot 4 Basic 3D Trail" (Unlicense).
  — [Godot Asset Library search results incl. EDGEFLUX Lite](https://godotengine.org/asset-library/asset/edit/25155); [TrailRenderer](https://godotengine.org/asset-library/asset/edit/20562); [GPUTrail](https://gh.r-mj.com/celyk/GPUTrail); [gm_trail](https://github.com/HungryProton/gm_trail); [Godot forum: slash animation with trails](https://forum.godotengine.org/t/slash-animation-with-trails/52513)

### Inferences
- **VFX list with conventions** (sizes are for a ~1.8 m character; times are real time, not slowed by hitstop unless noted):
  1. **Weapon trail** (P1). A ribbon between blade-base and blade-tip sockets, sampled every physics/render frame.
     - Only visible during the action's active window, plus a fade.
     - Point lifetime ≈0.10–0.15 s for lights and ≈0.15–0.25 s for heavies.
     - Width = the blade length (two edge vertices per sample).
     - Alpha fades from about 0.6 at the newest sample to 0 at the oldest, with additive or soft-additive white/pale-blue unshaded material.
     - Catmull-Rom subdivide between samples so fast swings don't look faceted.
     - Freeze it during hitstop: don't age the points, so the trail "hangs" at impact. This sells the stop without a flash.
  2. **Flesh hit** (P1). A blood spray cone aimed along the swing direction (`ev.direction`), not along the surface normal.
     - Dark red (≈#6a0000–#a01010), 10–25 small stretched quads or droplets.
     - Lifetime 0.3–0.5 s with gravity, plus a short mist puff.
     - Heavies get about twice the count and speed.
     - Optional floor decal (`Decal` node) where droplets land, faded out after N s and capped at ~20 decals.
  3. **Block sparks** (P1). The current CPU sparks fit.
     - Small (6–12), orange-white, short (≈0.15–0.25 s), along the surface normal.
     - Velocity-stretched quads look better than cubes.
  4. **Deflect** (P1).
     - Bigger, brighter gold/white sparks (20–40), faster and with a wider spread.
     - Plus a camera-facing star/flare billboard at the contact point: scale ~0.5→1.2 m over 0.08 s, then fade in about 0.1 s.
     - Plus an OmniLight3D pulse (energy spike, range ~3 m, ≤0.1 s) to light the faces and blades of both fighters.
     - This is a local flash at the contact point, not a full-screen or body flash, so it matches the user's no-hit-flash preference.
     - The deflect must look and sound clearly different from a block: size, brightness, pitch.
  5. **Guard break** (P1). A radial shockwave ring (a scaled, fading torus or a quad with a ring texture) at the victim's chest, plus a dust/debris burst, a larger shake, and the guard-break body reaction.
  6. **Dust** (P2). Footsteps on dirt (a tiny puff, 3–5 particles), roll start and end, landings, and body falls (a bigger ground-level ring of soft brown-grey billboards, lifetime 0.6–1.0 s, slow expansion and drag). Fire them from the same events as the sounds.
  7. **Heal glow** (P3). Soft warm-gold particles rising around the body plus a brief warm OmniLight. Avoid a full-body emissive flash, since the user dislikes flashing.
  8. **Enemy telegraph glint** (optional P3). A brief glint on the enemy weapon at the start of a perilous/unblockable attack, combined with the attack's vocal grunt.
- Colour language to keep consistent: white/blue = player weapon motion; red = flesh damage; orange = blocked (contact without damage); gold/white plus star = deflect (success); large ring plus dust = guard break (opening).

### Gaps
- No primary FromSoftware source (GDC talk or interview) describes the deflect VFX design. The spark/glint behaviour above is community-reported.
- I found no authoritative numeric guidance for trail lifetime, width or particle counts. The values above are starting points to tune in the F4 panel.

## 4. Godot 4.7 implementation techniques

### Takeaway
- Keep CPUParticles3D for one-shot bursts, or move to GPUParticles3D with pre-built pooled scenes.
- Build the weapon trail as a custom `ImmediateMesh` (or an `ArrayMesh` updated each frame) ribbon from blade sockets, not with GPU particle trails.
- Use `AudioStreamRandomizer` for takes and pitch/volume variation, and pooled `AudioStreamPlayer3D`s fired from gameplay events (HitEvent, ActionData windows).
- Do screen effects with a `CompositorEffect` (Forward+/Mobile) or a full-screen quad.
- Keep reactions body-driven rather than flashing.

### Cited Findings
- GPU vs CPU particles:
  - GPU particles can render "hundreds of thousands" of particles, support custom particle shaders, attractors (Box/Sphere/VectorField) and collision (Box, Sphere, SDF, HeightField).
  - CPU particles are "less flexible", "work on a wider range of hardware", and don't have all the GPU options.
  — [Godot docs: 3D particle systems](https://docs.godotengine.org/en/stable/tutorials/3d/particles/index.html)
- GPU particle trails:
  - Enable trails and set the lifetime, then choose a draw-pass mesh: `RibbonTrailMesh` (shape Cross or Flat, `Size`) or `TubeTrailMesh` (`Radius`, `Radial Steps`).
  - `Sections` × `Section Length` sets the length, with `Section Segments`/`Section Rings` for smoothness and a `Curve` for head-to-tail width.
  - The material must enable `Use Particle Trails`.
  - "Particle trails are only supported in the Forward+ and Mobile renderers, not Compatibility."
  — [Godot docs: particle trails](https://docs.godotengine.org/en/stable/tutorials/3d/particles/trails.html)
- `AudioStreamRandomizer`:
  - `playback_mode` defaults to `PLAYBACK_RANDOM_NO_REPEATS`; streams have weights.
  - `random_pitch` is a frequency multiplier: pitch is picked between `1/random_pitch` and `random_pitch`, so 1.0 means no variation and 2.0 means half to double.
  - The current docs also have `random_pitch_semitones` (linked to `random_pitch`) and `random_volume_offset_db`.
  — [Godot docs: AudioStreamRandomizer](https://docs.godotengine.org/en/stable/classes/class_audiostreamrandomizer.html)
- `AudioStreamPlayer3D` defaults and the attenuation filter: see Q1. — [Godot docs: AudioStreamPlayer3D](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html)
- Compositor:
  - Custom `CompositorEffect`s run on the rendering thread at chosen 3D pipeline stages, e.g. `EFFECT_CALLBACK_TYPE_POST_TRANSPARENT`, usually as compute shaders over the colour buffer.
  - They attach to WorldEnvironment (all viewports) or a Camera3D.
  - Mobile and Forward+ only.
  - For shipping, use precompiled GLSL; runtime compile is fine for prototyping.
  — [Godot docs: The Compositor](https://docs.godotengine.org/en/stable/tutorials/rendering/compositor.html)

### Inferences
- **Weapon trail implementation** (recommended over plugins for control and no licence questions):
  - Add `Marker3D` sockets `blade_base` and `blade_tip` under the existing sword grip attachment.
  - A `WeaponTrail` node (`MeshInstance3D` + `ImmediateMesh`, `top_level = true` so it renders in world space) keeps a ring buffer of `(base, tip, time)` samples. It appends a sample each `_process` while `emitting`, drops samples older than `lifetime`, and rebuilds a `PRIMITIVE_TRIANGLE_STRIP` with UV.x = age/lifetime for the alpha fade.
  - Start and stop it from ActionData windows: a `trail_start`/`trail_end` pair, or reuse the active-hit window. Put lifetime, width and colour in a `data/` resource, as the CLAUDE.md rule requires.
  - During hitstop, pause ageing so the trail freezes.
  - `GPUParticles3D` trails are a poor fit: they trail particle motion from an emitter, and the docs show them for projectile-like streaks. Prefer them for magic and sparks.
  - If a plugin is wanted, EDGEFLUX Lite (MIT, no textures) is the closest match. Check its current release and licence first.
- **Particles:**
  - CPUParticles3D is fine at this scale (tens of particles per hit). The bigger fix is to stop `new()`-ing them per hit: instance pre-made `.tscn` effect scenes, pool 4–8 per type, and `restart()` them.
  - Use `GPUParticles3D` where trails, sub-emitters or collision with the floor are wanted, e.g. blood droplets that hit the ground and spawn decals.
  - Use stretched quads (`QuadMesh` with billboard set to particles, plus velocity-aligned scaling) instead of `BoxMesh` for sparks.
- **Screen effects:**
  - Radial blur or chromatic aberration on heavy hits and deflects can be a `CompositorEffect` (compute shader) on the Camera3D.
  - A simpler option: a full-screen `MeshInstance3D` quad in front of the camera, or a `CanvasLayer` + `ColorRect` with a screen-texture shader (`hint_screen_texture`). Drive its strength from a tween: 0→peak in about 1 frame, decaying over about 0.1–0.15 s.
  - Use it sparingly: deflect and guard break only, at low strength.
  - The user prefers body reactions over flashing, so make the existing hit-jolt (`scripts/dummy/hit_jolt.gd`), hitstop, trail freeze, local light pulse and directional sparks/blood the primary hit language. No full-body emissive flash or full-screen white flash.
- **Event timing: code-timed vs animation Call Method tracks:**
  - Combat sounds (hit, block, deflect, guard break) must fire from gameplay results (`HitEvent`), as now, because the outcome is only known at contact.
  - Swing whooshes and trails fit `ActionData` windows (action time), alongside hit windows, so they stay in sync when actions are retimed.
  - Footsteps, cloth and body-fall sounds tie to animation poses, so use AnimationPlayer Method/Audio tracks on the imported clips, or contact detection from foot height/velocity, which `StrafeBlend` already partly computes.
  - Caveat: Call Method tracks on blended or crossfaded clips can fire twice or be skipped during blends, which is why code-side contact detection is often more robust in a blend-tree setup. This is engine knowledge, not re-verified against a source here.
- **Pooled audio:**
  - An `SfxBank` autoload maps id → `AudioStreamRandomizer` `.tres` in `data/sfx/` (feel values in `data/` per CLAUDE.md).
  - It owns a pool of ~16 `AudioStreamPlayer3D`s and plays `play_at(id, pos, bus)`.
  - It drops the request if more than N instances of the same id are already playing (see Q5).

### Gaps
- I did not verify any Godot 4.6/4.7-specific changes to particles, the Compositor or audio from release notes. The docs fetched are "stable", which may be 4.5–4.7. `random_pitch_semitones` suggests a recent version.
- I did not verify whether CPUParticles3D supports trails in 4.7. The trails page mentions only GPUParticles3D.
- I found no primary source on Call Method track reliability during AnimationTree blends.

## 5. Mixing: priority, ducking, voice limits, loudness

### Takeaway
Use a small bus tree:
- Master: Compressor → HardLimiter.
- SFX, with sub-buses Combat, Foley, Voice.
- Music.
- Ambience.

Sidechain-duck Foley, Ambience and Music briefly from the Combat bus so hits cut through. Cap identical sounds at 2–3 voices and about 16–24 total.

### Cited Findings
- Godot's Compressor:
  - Attenuates the signal above a threshold, by an amount set by Ratio.
  - Can be sidechained to another bus, which is commonly used to duck music/SFX under voices.
  - A slower attack accentuates transients and so the "punch" of SFX.
  — [Godot docs: audio effects](https://docs.godotengine.org/en/stable/tutorials/audio/audio_effects.html)
- The old Limiter is deprecated. Use HardLimiter, which predicts peaks and smoothly applies gain reduction so the output never crosses the ceiling. Best practice: compression before a limiter, with the limiter last on Master; optionally an EQ to cut lows that small speakers can't reproduce. — [Godot docs: audio effects](https://docs.godotengine.org/en/stable/tutorials/audio/audio_effects.html)
- `AudioStreamPlayer3D.max_polyphony` defaults to 1, and the oldest voice is cut when the limit is exceeded. — [Godot docs: AudioStreamPlayer3D](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html)
- Long tails on frequent impacts cause fatigue; trim them to a few hundred ms. — [Violet Recording: impact sounds](https://violetrecording.com/how-to-make-impact-sounds/)

### Inferences
- **Bus layout:**
  - `Master` (Compressor, ratio ~3:1, threshold ~-12 dB → HardLimiter, ceiling about -1 dBFS).
  - `SFX` → `Combat` (hits, block, deflect, guard break) and `Foley` (footsteps, cloth, roll), `Voice` (grunts), `UI`.
  - `Music` and `Ambience` are separate.
  - Put a Compressor with sidechain = `Combat` on `Foley`, `Ambience` and `Music`, with fast attack, ~150–250 ms release and 3–6 dB of reduction, so hits duck the bed.
  - For the deflect, a code-driven duck (tween the bus volume -6 dB for ~0.2 s) gives a guaranteed "moment of silence around the ring" effect.
- **Priority and voice limits:**
  - Per sound id, at most 2–3 simultaneous instances; drop the new one, or replace the oldest if the new one is louder or higher-tier.
  - Global SFX pool ~16–24 voices.
  - Priority order: deflect > guard break > player hurt > hit > block > enemy vocal > swing > foley > ambience.
  - Footsteps and cloth from off-screen or distant enemies drop first.
  - De-duplicate within one frame: a multi-hit sweep hitting the same target in one frame plays one impact.
- **Loudness:**
  - No source for game-specific targets was found in this pass. A common console guideline is about -24 LUFS integrated (±2) for home platforms, but it is not cited here (see Gaps).
  - In practice for a prototype: normalise each sample to a consistent peak or loudness before import, set relative levels per category in the `SfxBank` data, and let the HardLimiter only catch peaks.
- Hitstop also shapes the mix: by freezing animation for 50–120 ms while the impact sound plays, the impact gets a clean slot before the next whoosh or foley. Don't pitch-shift or slow combat audio during hitstop. The F2 slow-mo debug mode can keep the audio at normal speed.

### Gaps
- No source was fetched for loudness targets (e.g. Sony ASWG-R001 -24 LUFS, or similar platform recommendations). This needs a citation before the report states numbers.
- No GDC or A Sound Effect primary source on combat mix priority/ducking (God of War, Sekiro, etc.) was retrieved. The God of War / Sekiro audio talks suggested in the brief weren't found in this pass.
- The exact name of the Godot Compressor sidechain property (`sidechain` on `AudioEffectCompressor`) was not confirmed from the fetched page. That page only describes the concept.
