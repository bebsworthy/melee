"""Soften UAL1 Jog_Fwd_Loop by editing its Rigify control curves.

Source: UAL1.blend from downloads/Universal Animation Library[Source].zip (CC0); unzip it
outside the repo. Output kept in the repo: assets/animations/UAL1_Jog_Soft_RM.glb
(made with the defaults below). See docs/design/05-ual-source-catalog.md.

Run: /Applications/Blender.app/Contents/MacOS/Blender -b UAL1.blend --python tools/blender/soften_jog.py --
     [--stride 0.7] [--bounce 0.45] [--lift 0.8] [--twist 0.65] [--arms 0.6]
     [--name Jog_Fwd_Soft_Loop] [--out file.glb]
     [--render dir --view side|front]   (side-by-side PNG frames vs the original at 5 m/s)

Edits (all on the control rig, legs are in IK mode):
- root location Y (travel) and foot_ik.L/R location Y (fore/aft) scaled by --stride
  about the feet's mean, so planted feet stay planted while each step gets shorter;
- torso location Z (the body bounce) scaled by --bounce about its time-mean;
- foot_ik.L/R location Z (foot lift) scaled by --lift about the ground;
- chest twist (rotation Z) scaled by --twist about its mean;
- arm swing: upper_arm_fk.L/R rotations scaled by --arms, elbow pump by (1 + arms) / 2.
"""
import bpy, sys, math, os

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opt = {"stride": 0.7, "bounce": 0.45, "lift": 0.8, "twist": 0.65, "arms": 0.6, "name": "Jog_Fwd_Soft_Loop",
       "out": "", "render": "", "src": "Jog_Fwd_Loop", "dry": "0", "view": "side"}
for i in range(0, len(argv), 2):
    k = argv[i].lstrip("-")
    opt[k] = type(opt[k])(argv[i + 1]) if not isinstance(opt[k], str) else argv[i + 1]

arm = bpy.data.objects["Armature"]
src = bpy.data.actions[opt["src"]]
F0, F1 = src.frame_range


def bag(action):
    return action.layers[0].strips[0].channelbag(action.slots[0])


def curve(action, path, index):
    for f in bag(action).fcurves:
        if f.data_path == path and f.array_index == index:
            return f
    raise KeyError(f"{path}[{index}]")


def time_mean(fc, n=280):
    return sum(fc.evaluate(F0 + (F1 - F0) * i / n) for i in range(n)) / n


def scale(fc, factor, center):
    for kp in fc.keyframe_points:
        for attr in ("co", "handle_left", "handle_right"):
            v = getattr(kp, attr)
            v[1] = center + factor * (v[1] - center)
    fc.update()


def make_soft():
    new = src.copy()
    new.name = opt["name"]
    s = opt["stride"]
    scale(curve(new, 'pose.bones["root"].location', 1), s, 0.0)
    ys = [curve(new, f'pose.bones["foot_ik.{side}"].location', 1) for side in "LR"]
    mid = (time_mean(ys[0]) + time_mean(ys[1])) / 2.0
    for fc in ys:
        scale(fc, s, mid)
    for side in "LR":
        scale(curve(new, f'pose.bones["foot_ik.{side}"].location', 2), opt["lift"], 0.0)
    t = curve(new, 'pose.bones["torso"].location', 2)
    scale(t, opt["bounce"], time_mean(t))
    c = curve(new, 'pose.bones["chest"].rotation_euler', 2)
    scale(c, opt["twist"], time_mean(c))
    # Arm swing: FK upper arms (all axes) and the elbow pump, each about its own mean.
    for side in "LR":
        for i in range(3):
            fc = curve(new, f'pose.bones["upper_arm_fk.{side}"].rotation_euler', i)
            scale(fc, opt["arms"], time_mean(fc))
        fc = curve(new, f'pose.bones["forearm_fk.{side}"].rotation_euler', 0)
        scale(fc, (1.0 + opt["arms"]) / 2.0, time_mean(fc))
    return new


def use(obj, action):
    obj.animation_data.action = action
    obj.animation_data.action_slot = action.slots[0]


def measure(action, label):
    """Pelvis bounce, step length, root speed and planted-foot slip (DEF bones)."""
    use(arm, action)
    pb = arm.pose.bones
    samples = []
    n = int((F1 - F0) * 4)
    for i in range(n + 1):
        f = F0 + (F1 - F0) * i / n
        bpy.context.scene.frame_set(int(f), subframe=f - int(f))
        samples.append((pb["pelvis"].head.z, pb["ball_l"].head.copy(), pb["ball_r"].head.copy(),
                        pb["root"].head.y))
    zs = [x[0] for x in samples]
    travel = abs(samples[-1][3] - samples[0][3])
    slip = 0.0
    for k in (1, 2):
        low = min(x[k].z for x in samples)
        run = []
        for x in samples + [None]:
            if x is not None and x[k].z < low + 0.015:
                run.append(x[k].y)
            elif run:
                slip = max(slip, max(run) - min(run))
                run = []
    dur = (F1 - F0) / bpy.context.scene.render.fps
    print(f"MEASURE {label:<20} bounce {100 * (max(zs) - min(zs)):5.1f} cm  step {travel / 2:4.2f} m  "
          f"native {travel / dur:4.2f} m/s  planted-ball slip {100 * slip:4.1f} cm")
    return travel / dur


soft = make_soft()
v_src = measure(src, opt["src"])
v_new = measure(soft, opt["name"])
print(f"RATE_AT_5MS {opt['src']} {5.0 / v_src:.2f}x  {opt['name']} {5.0 / v_new:.2f}x")

if opt["out"]:
    use(arm, soft)
    for a in list(bpy.data.actions):
        if a != soft:
            bpy.data.actions.remove(a)
    for o in bpy.context.view_layer.objects:
        o.select_set(o.name in ("Armature", "Mannequin"))
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=opt["out"], export_format="GLB", use_selection=True, export_yup=True,
        export_apply=True, export_texcoords=True, export_normals=True, export_tangents=False,
        export_rest_position_armature=True, export_def_bones=True, export_skins=True, export_morph=True,
        export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
        export_optimize_animation_size=False, export_optimize_animation_keep_anim_armature=True)
    print("EXPORTED", opt["out"])


# --- side-by-side preview: both clips moving at 5 m/s, camera tracking from the side ----------
def render_compare(out_dir, speed=5.0, seconds=4.0):
    sc = bpy.context.scene
    fps = sc.render.fps
    nframes = int(seconds * fps)
    for o in bpy.data.objects:
        if o.name.startswith("WGT"):
            o.hide_render = True
    mesh = bpy.data.objects["Mannequin"]
    # Duplicate rig + body for the original clip (operator remaps the rig's self-references).
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True); mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.duplicate()
    arm2 = [o for o in bpy.context.selected_objects if o.type == "ARMATURE"][0]

    mover = bpy.data.objects.new("Mover", None)
    sc.collection.objects.link(mover)
    mover.location = (0, 0, 0); mover.keyframe_insert("location", frame=0)
    mover.location = (0, -speed * nframes / fps, 0); mover.keyframe_insert("location", frame=nframes)
    for fc in mover.animation_data.action.layers[0].strips[0].channelbag(mover.animation_data.action.slots[0]).fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "LINEAR"

    def in_place(action):
        a = action.copy()
        curve(a, 'pose.bones["root"].location', 1).mute = True
        return a

    rows = [(arm2, in_place(src), v_src, +1.6, f"original  {5.0 / v_src:.2f}x"),
            (arm, in_place(soft), v_new, -1.6, f"edited  {5.0 / v_new:.2f}x")]
    for rig, action, native, y, label in rows:
        rig.parent = mover
        rig.pose.bones["root"].location = (0, 0, 0)  # muted travel curve: hold root at origin
        rig.location = (0, y, 0) if opt["view"] == "side" else (-y * 0.6, 0, 0)
        ad = rig.animation_data
        ad.action = None
        track = ad.nla_tracks.new()
        strip = track.strips.new(action.name, 0, action)
        if hasattr(strip, "action_slot") and strip.action_slot is None:
            strip.action_slot = action.slots[0]
        print("STRIP", rig.name, action.name, "slot", getattr(strip, "action_slot", None))
        strip.scale = native / speed  # stretch so travel matches `speed`
        cycle = (F1 - F0) * strip.scale
        strip.repeat = math.ceil(nframes / cycle) + 1
        txt = bpy.data.curves.new(label, "FONT"); txt.body = label; txt.size = 0.28; txt.align_x = "CENTER"
        t = bpy.data.objects.new(label, txt); sc.collection.objects.link(t)
        t.parent = mover
        if opt["view"] == "side":
            t.location = (0, y, 2.15); t.rotation_euler = (math.pi / 2, 0, math.pi / 2)
        else:
            t.location = (-y * 0.6, 0, 2.15); t.rotation_euler = (math.pi / 2, 0, 0)

    def mat(name, rgb):
        m = bpy.data.materials.new(name); m.use_nodes = True
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (*rgb, 1)
        return m
    floor_m, line_m, text_m = mat("floor", (0.32, 0.34, 0.38)), mat("line", (0.9, 0.9, 0.9)), mat("text", (0.05, 0.05, 0.05))
    for o in bpy.data.objects:
        if o.type == "FONT":
            o.data.materials.append(text_m)
    length = speed * seconds + 12
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, -length / 2 + 6, 0))
    fl = bpy.context.active_object; fl.scale = (4, length, 1); fl.data.materials.append(floor_m)
    for i in range(int(length) + 1):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 6 - i, 0.002))
        ln = bpy.context.active_object; ln.scale = (4, 0.03, 0.004); ln.data.materials.append(line_m)

    cam_d = bpy.data.cameras.new("cam"); cam_d.lens = 30
    cam = bpy.data.objects.new("cam", cam_d); sc.collection.objects.link(cam)
    cam.parent = mover
    if opt["view"] == "side":
        cam.location = (8.0, 0, 1.3); cam.rotation_euler = (math.radians(88), 0, math.radians(90))
    else:  # from in front of the runners, looking back along +Y
        cam.location = (0, -7.5, 1.4); cam.rotation_euler = (math.radians(86), 0, 0)
    sc.camera = cam
    sun_d = bpy.data.lights.new("sun", "SUN"); sun_d.energy = 3.5
    sun = bpy.data.objects.new("sun", sun_d); sc.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(60))
    sc.world.color = (0.55, 0.6, 0.68)
    if sc.world.use_nodes:
        bg = next((n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND"), None)
        if bg: bg.inputs["Color"].default_value = (0.55, 0.6, 0.68, 1)

    for f in (0, 7, 14):
        sc.frame_set(f)
        print("CHECK frame", f, [(r.name, round(r.pose.bones["pelvis"].head.z, 3), round(r.pose.bones["ball_l"].head.y, 3)) for r in (arm, arm2)])
    sc.render.resolution_x, sc.render.resolution_y = 1280, 560
    sc.render.resolution_percentage = 100
    sc.frame_start, sc.frame_end = 0, nframes - 1
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = os.path.join(out_dir, "f_")
    try:
        sc.eevee.taa_render_samples = 8
    except Exception:
        pass
    if opt.get("dry") != "1":
        bpy.ops.render.render(animation=True)
    print("RENDERED", out_dir)


if opt["render"]:
    render_compare(opt["render"])
