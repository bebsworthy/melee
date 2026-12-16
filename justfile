# Melee prototype commands. Run `just` to list them.

godot := env("GODOT", "godot")
blender := env("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")
woosh := env("WOOSH_DIR", home_directory() / "woosh")
# runqueue: heavy runs wait for room on the machine (shared by many agents); empty when
# `queue` isn't installed. Godot and Blender aren't known to it as heavy: hence --heavy.
# Interactive recipes (play, edit, anim, mocap) aren't queued: they'd hold a slot.
q := `command -v queue || true`
qh := if q == "" { "" } else { q + " --heavy" }

# List recipes
default:
    @just --list --unsorted

# --- game ---------------------------------------------------------------------------------

# Play the arena (main scene); extra args go to the game, e.g. `just play --hitgrid --turn`
play *args:
    {{godot}} --path . scenes/arena/arena.tscn {{ if args != "" { "-- " + args } else { "" } }}

# Play the Trial of Arms (the colosseum); G opens and shuts the gates
trial *args:
    {{godot}} --path . scenes/trial/trial.tscn {{ if args != "" { "-- " + args } else { "" } }}

# Pictures of the colosseum from set places, e.g. `just trial-shots /tmp/shots --only=play,box --fps`
trial-shots dir *args:
    mkdir -p {{dir}}
    {{qh}} {{godot}} --path . scenes/trial/trial.tscn -- --shots={{absolute_path(dir)}} {{args}}

# Open the project in the Godot editor
edit:
    {{godot}} --path . -e

# All tests: import, smoke scenes, gdUnit4 (never trust a bare Godot exit code; each run is queued)
test *args:
    tools/run_tests.sh {{args}}

# Re-import assets (after adding or regenerating files)
import:
    {{qh}} {{godot}} --headless --path . --import

# Scripted run/sprint/turn/stop check of the arena; `just smoke --shots=<dir>` saves PNGs
smoke *args:
    {{qh}} {{godot}} --path . scenes/arena/arena.tscn -- --smoke {{args}}

# The same check headless with a timeout (agents), e.g. `just smoke-headless --only=gear`
smoke-headless *args:
    {{qh}} perl -e 'alarm shift; exec @ARGV' 480 {{godot}} --headless --path . scenes/arena/arena.tscn -- --smoke {{args}}

# --- debug scenes -------------------------------------------------------------------------

# Clip viewer, e.g. `just anim --filter=sword` or `just anim --sweep=<clip,...>`
anim *args:
    {{godot}} --path . scenes/debug/anim_viewer.tscn {{ if args != "" { "-- " + args } else { "" } }}

# Raw mocap takes in assets/_private/rokoko/
mocap:
    {{godot}} --path . scenes/debug/mocap_viewer.tscn

# Hit-coverage grids, e.g. `just hitgrid --turn` or `just hitgrid --footslide --free`
hitgrid *args:
    {{qh}} {{godot}} --path . scenes/arena/arena.tscn -- --hitgrid {{args}}

# Frame-data sheet (balance) to docs/balance/frame-data.md; `just frame-data --log` adds logs/combat.log counts
frame-data *args:
    {{qh}} {{godot}} --headless --path . -s res://tools/frame_data.gd -- --out=docs/balance/frame-data.md {{args}}

# Print what the imported assets contain (clip lengths, root motion, sockets)
inspect:
    {{qh}} {{godot}} --headless --path . -s res://tools/inspect_assets.gd

# --- generators ---------------------------------------------------------------------------

# Regenerate the Input Map from tools/setup_input_map.gd
input-map:
    {{godot}} --headless --path . -s res://tools/setup_input_map.gd

# Rewrite default_bus_layout.tres (audio buses)
audio-buses:
    {{godot}} --headless --path . -s res://tools/setup_audio_buses.gd

# Synthesize the combat SFX takes; `just sfx --library` also rewrites data/audio/sfx_library.tres
sfx *args:
    {{qh}} {{godot}} --headless --path . -s res://tools/make_sfx.gd {{ if args != "" { "-- " + args } else { "" } }}
    {{qh}} {{godot}} --headless --path . --import

# Rebuild the colosseum: statues posed in Godot, textures and meshes in Blender, then the scene
arena-assets *args:
    mkdir -p blend/statues && touch blend/.gdignore
    {{qh}} {{godot}} --headless --path . -s res://tools/pose_statues.gd -- --out={{justfile_directory()}}/blend/statues
    {{qh}} {{blender}} -b --python-exit-code 1 --python tools/blender/arena/export_arena.py -- --statues={{justfile_directory()}}/blend/statues {{args}}
    just import
    just colosseum

# Put scenes/trial/colosseum.tscn together from assets/arena/ (props, fires, collision, light)
colosseum:
    {{qh}} {{godot}} --headless --path . -s res://tools/make_colosseum.gd

# Copy the Kenney recordings from downloads/ into assets/audio/kenney/
kenney:
    tools/import_kenney.sh
    {{qh}} {{godot}} --headless --path . --import

# Extract the UAL mannequin mesh from UAL1_RM.glb
mannequin:
    {{qh}} {{godot}} --headless --path . -s res://tools/extract_mannequin.gd

# Soften a UAL jog clip in Blender, e.g. `just soften-jog ~/ual/UAL1.blend --out assets/animations/UAL1_Jog_Soft_RM.glb`
soften-jog blend *args:
    {{qh}} {{blender}} -b {{blend}} --python tools/blender/soften_jog.py -- {{args}}

# --- Woosh (AI sound effects, weights CC-BY-NC: outputs stay in assets/_private/) ----------

# Web page: prompt -> takes -> save to assets/_private/sfx/woosh/ (http://127.0.0.1:7861)
woosh-studio port="7861":
    uv run --project {{woosh}} python tools/woosh/sfx_studio.py --woosh {{woosh}} --port {{port}}

# Batch takes from a prompts JSON, e.g. `just woosh-gen tools/woosh/prompts_clangs.json /tmp/clangs 6`
woosh-gen prompts out takes="6":
    cd {{woosh}} && uv run python {{justfile_directory()}}/tools/woosh/gen_oneshots.py {{absolute_path(prompts)}} {{absolute_path(out)}} {{takes}}

# Cut picked takes to length, timing and loudness, e.g. `just woosh-cut tools/woosh/picks_combat.json /tmp/takes assets/_private/sfx/woosh`
woosh-cut picks takes out:
    cd {{woosh}} && uv run python {{justfile_directory()}}/tools/woosh/cut_takes.py {{absolute_path(picks)}} {{absolute_path(takes)}} {{absolute_path(out)}}

# Install Woosh and its weights (~3.5 GB) into $WOOSH_DIR (default ~/woosh)
woosh-install:
    test -d {{woosh}} || git clone https://github.com/SonyResearch/Woosh.git {{woosh}}
    cd {{woosh}} && uv sync --extra cpu --python 3.12
    cd {{woosh}} && test -f checkpoints/Woosh-DFlow/weights.safetensors || ( \
        gh release download v1.0.0 -R SonyResearch/Woosh -p Woosh-AE.zip -p TextConditionerA.zip -p Woosh-DFlow.zip \
        && unzip -oq Woosh-AE.zip && unzip -oq TextConditionerA.zip && unzip -oq Woosh-DFlow.zip \
        && rm Woosh-AE.zip TextConditionerA.zip Woosh-DFlow.zip )
