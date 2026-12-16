# Audio credits

| Files | Source | Licence |
|---|---|---|
| `sfx/*.wav` (flesh hits, player hurt, guard-break boom, whooshes, body fall, heal) | Synthesized by `tools/make_sfx.gd` in this repo | Ours, CC0 |
| `kenney/impactMetal_*`, `impactSoft_medium_*`, `impactWood_heavy_*`, `impactPlate_heavy_*`, `footstep_concrete_*` (block, deflect, guard break, shield block and parry, roll thud, footsteps) | Kenney, *Impact Sounds* 1.0 (kenney.nl), peak-normalized | CC0 (`kenney/License-impact-sounds.txt`) |
| `kenney/drawKnife*`, `cloth*`, `creak*` (deflect scrape, roll cloth, the arena's gates rising) | Kenney, *RPG Audio* (kenney.nl), peak-normalized | CC0 (`kenney/License-rpg-audio.txt`) |
| `voice/vox_player_{effort,hurt}_*` | *15 vocal male strain/hurt/pain/jump sounds* by qubodup ([opengameart.org](https://opengameart.org/content/15-vocal-male-strainhurtpainjump-sounds)), pitched, trimmed, peak-normalized | CC0 |
| `voice/vox_player_death_*`, `vox_knight_*` | *Male Grunt/Yelling sounds* by HaelDB ([opengameart.org](https://opengameart.org/content/male-gruntyelling-sounds)), same | CC0 (also offered under OGA-BY 3.0) |
| `voice/vox_hollow_*` | *Zombies Sound Pack* by artisticdude ([opengameart.org](https://opengameart.org/content/zombies-sound-pack)), same | CC0 |

`tools/import_voices.sh` makes the voice takes from those packs in `downloads/`. `tools/import_kenney.sh` copies the Kenney takes from the packs in `downloads/` (git-ignored). More CC0 recordings: Freesound filtered to CC0. Non-redistributable packs (Sonniss GDC bundles) go in `assets/_private/` only. AI-generated clangs, flesh hits, whooshes, falls, the heal and the arena's gates (Sony's Woosh model, weights CC-BY-NC) are in `assets/_private/sfx/woosh/` (see its README; make more with `tools/woosh/sfx_studio.py`); `assets/_private/sfx/sfx_private.tres` plays them instead of the events above when present (the synthesized and Kenney takes are what a public clone hears). To use recordings, list them in `RECORDED` in `tools/make_sfx.gd` and rewrite the library (`-- --library`), or add them to an event's `streams` in `data/audio/sfx_library.tres`.
