# Audio credits

| Files | Source | Licence |
|---|---|---|
| `sfx/*.wav` (flesh hits, player hurt, guard-break boom, whooshes, body fall, heal) | Synthesized by `tools/make_sfx.gd` in this repo | Ours, CC0 |
| `kenney/impactMetal_*`, `impactSoft_medium_*`, `impactWood_heavy_*`, `impactPlate_heavy_*`, `footstep_concrete_*` (block, deflect, guard break, shield block and parry, roll thud, footsteps) | Kenney, *Impact Sounds* 1.0 (kenney.nl), peak-normalized | CC0 (`kenney/License-impact-sounds.txt`) |
| `kenney/drawKnife*`, `cloth*` (deflect scrape, roll cloth) | Kenney, *RPG Audio* (kenney.nl), peak-normalized | CC0 (`kenney/License-rpg-audio.txt`) |

`tools/import_kenney.sh` copies the Kenney takes from the packs in `downloads/` (git-ignored). More CC0 recordings: Freesound filtered to CC0. Non-redistributable packs (Sonniss GDC bundles) go in `assets/_private/` only. AI-generated clangs (Sony's Woosh model, weights CC-BY-NC) are in `assets/_private/sfx/woosh/` (see its README; make more with `tools/woosh/sfx_studio.py`); `assets/_private/sfx/sfx_private.tres` plays them for block and deflect when present. To use recordings, list them in `RECORDED` in `tools/make_sfx.gd` and rewrite the library (`-- --library`), or add them to an event's `streams` in `data/audio/sfx_library.tres`.
