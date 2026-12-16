# Builds everything the arena scene needs and writes it to assets/arena/:
# textures/*.jpg, colosseum.glb and props/*.glb (about a minute).
#
#   godot --headless --path . -s res://tools/pose_statues.gd -- --out=$PWD/blend/statues
#   Blender -b --python tools/blender/arena/export_arena.py -- --statues=$PWD/blend/statues
#   godot --headless --path . --import
#   godot --headless --path . -s res://tools/make_colosseum.gd      # the scene
# (`just arena-assets` runs all four.) --only=textures|meshes does one half.

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arena_textures  # noqa: E402
import make_colosseum  # noqa: E402
import make_props  # noqa: E402


def main(argv):
    opt = dict(a.lstrip("-").split("=", 1) for a in argv if "=" in a)
    only = opt.get("only", "")
    if only != "meshes":
        arena_textures.make_all()
    if only != "textures":
        make_colosseum.make()
        make_colosseum.finish()
        make_props.make(opt.get("statues"))
        make_props.finish()


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
