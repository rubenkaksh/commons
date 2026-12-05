"""Render Vidanta hero sprites from one rigged 3D model with Blender (4.2+ or 5.x).

One model gives every view and animation frame, so all angles match (the FLUX
views were separate generations and drifted). Output goes straight into
app/assets/art/ with the file names the game loads (see the spec
docs/specs/2026-09-27-blender-sprite-pipeline.md).

Views (angle from the hero's front, seen by a viewer on the hero's right or left):
  0 front, 1 front-right, 2 right, 3 back-right, 4 back, 5 front-left, 6 left, 7 back-left.
In views 1-3 the hero's nose points to screen-right; in 5-7 to screen-left.

Files:
  <hero>_view_<v>.png            idle pose (first frame of the idle action, or the rest pose)
  <hero>_<anim>_<v>_<f>.png      animation frames, f = 0..n-1

Oblique mode (--oblique, G16, Task 16): the same model at the fixed 2.5D angle, with the
hero turned to 8 directions instead of the camera moving. Direction d faces d * 45 deg
clockwise from screen-right (0 right, 2 toward the camera, 4 left, 6 away), and files are
named for the game's oblique renderer:
  <hero>_<anim>_d<dir>_<frame>.png
Casts (q, f, ult) render an even frame count: the first half is the wind-up up to the
release pose, the second half the release, so hero_sprite.dart splits the clip in half.
  --anim idle=Idle:1 --anim run=Run:8 --anim fire=Fire:4 --anim dash=Dash:4 \\
  --anim q=Q:6 --anim f=F:6 --anim ult=Ult:8 --anim hit=Hit:2 --anim death=Death:6
  --gun art/models/smg.glb --gun-bone hand
A multi-part gun from build_guns.py (body, moving part, muzzle flash, actions) can play its own
actions over hero clips: --gun art/models/rifle.glb --gun-anim fire=Fire.

Run inside Blender:
  blender -b rook.blend --python tools/art/render_sprites.py -- --hero rook \\
      --anim run=Run:6 --anim swing=Attack:5 --anim hit=Hit:2 --anim q=Q:3 \\
      --idle Idle --out app/assets/art
or with the pip `bpy` module: python3 tools/art/render_sprites.py --model rook.glb --hero rook ...
"""

import argparse
import math
import os
import sys

try:  # Blender's Python. The pure naming/heading helpers import without it.
    import bpy
    from mathutils import Euler, Matrix, Vector
except ImportError:  # pragma: no cover - only when Blender is absent
    bpy = None
    Euler = None
    Matrix = None
    Vector = None

# View index -> (degrees from the hero's front, side: +1 = viewer on the hero's right, -1 = left).
VIEWS = {
    0: (0, 1),
    1: (45, 1),
    2: (90, 1),
    3: (135, 1),
    4: (180, 1),
    5: (45, -1),
    6: (90, -1),
    7: (135, -1),
}

# Animations whose frames loop (sampled without repeating the last frame).
LOOPING = {"run", "idle"}

# Oblique (2.5D) view, matching app/lib/render/oblique/oblique_camera.dart and
# Tuning.obliqueDepthScale: an orthographic camera this many degrees above the ground
# squashes world y by sin(elevation) = the depth scale, so the render matches the painter.
OBLIQUE_DEPTH_SCALE = 0.72
OBLIQUE_ELEVATION_DEG = math.degrees(math.asin(OBLIQUE_DEPTH_SCALE))  # ~46.05 deg

# Cast clips (G18): the wind-up frames come first, then the release frames, so the clip
# needs an even frame count for hero_sprite.dart to split it in half at the release.
CAST_ANIMS = ("q", "f", "ult")

# The hero holds a weapon parented to this bone (Task 16b's poly.pizza SMG).
DEFAULT_GUN_BONE = "hand"

# A glTF weapon imports with its own scale (Quaternius' SMG comes in 100x, 4 world units long), so
# _attach_gun bakes the transform and normalises: the barrel (the longest local axis) is scaled to
# GUN_LENGTH world units and turned onto the bone's +Y (the direction the hand points). These are
# the defaults for the KayKit rig, whose right-hand weapon slot is `handslot.r`.
GUN_LENGTH = 0.8
GUN_ROT_DEG = (0.0, 0.0, 90.0)
GUN_OFFSET = (0.0, 0.0, 0.0)

_FORWARD = {
    "-Y": (0.0, -1.0, 0.0),
    "+Y": (0.0, 1.0, 0.0),
    "-X": (-1.0, 0.0, 0.0),
    "+X": (1.0, 0.0, 0.0),
}


def oblique_heading_deg(dir_index):
    """The heading (degrees, clockwise from screen-right) direction [dir_index] faces.

    0 faces +x (screen right), 2 faces +y (toward the camera), 4 faces -x and 6 faces -y
    (away) -- the same table as app/lib/render/oblique/hero_sprite.dart's dirIndex().
    """
    return (dir_index * 45) % 360


def oblique_sprite_name(hero, anim, dir_index, frame):
    """`<hero>_<anim>_d<dir>_<frame>.png`, the name hero_sprite.dart loads."""
    return f"{hero}_{anim}_d{dir_index}_{frame}.png"


def split_cast_frames(count):
    """(wind-up, release) frame counts for a cast clip; refuses an odd [count]."""
    if count < 2 or count % 2 != 0:
        raise ValueError(f"a cast clip needs an even frame count, got {count}")
    half = count // 2
    return half, half


def load_model(path):
    """Opens a .blend or imports a .glb/.gltf/.fbx into an empty scene."""
    ext = os.path.splitext(path)[1].lower()
    if ext == ".blend":
        bpy.ops.wm.open_mainfile(filepath=path)
        return
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        raise ValueError(f"unsupported model format: {ext}")


def _hero_objects(scene):
    meshes = [o for o in scene.objects if o.type == "MESH" and not o.hide_render]
    armatures = [o for o in scene.objects if o.type == "ARMATURE"]
    if not meshes:
        raise RuntimeError("no visible mesh in the scene")
    return meshes, (armatures[0] if armatures else None)


def _world_bounds(meshes):
    deps = bpy.context.evaluated_depsgraph_get()
    lo = Vector((math.inf, math.inf, math.inf))
    hi = Vector((-math.inf, -math.inf, -math.inf))
    for o in meshes:
        ev = o.evaluated_get(deps)
        for corner in ev.bound_box:
            p = ev.matrix_world @ Vector(corner)
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    return lo, hi


def _set_action(armature, action):
    if armature is None:
        return
    if armature.animation_data is None:
        armature.animation_data_create()
    armature.animation_data.action = action
    # Blender 4.4+ slotted actions: pick the first slot if none was assigned.
    ad = armature.animation_data
    if hasattr(ad, "action_slot") and ad.action_slot is None and getattr(action, "slots", None):
        ad.action_slot = action.slots[0]


def _sample_frames(action, count, looping):
    start, end = action.frame_range
    if count <= 1:
        return [start]
    span = end - start
    step = span / count if looping else span / (count - 1)
    return [start + i * step for i in range(count)]


def _setup_render(scene, size, engine, light):
    scene.render.engine = engine
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    if hasattr(scene.render.image_settings, "media_type"):  # a source scene saved for video
        scene.render.image_settings.media_type = "IMAGE"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    if engine == "BLENDER_WORKBENCH":
        sh = scene.display.shading
        sh.light = light
        sh.color_type = "MATERIAL" if light == "FLAT" else "TEXTURE"
        sh.show_object_outline = True
        sh.object_outline_color = (0.1, 0.08, 0.12)
        sh.show_cavity = light != "FLAT"
    elif engine == "CYCLES":
        scene.cycles.samples = 16
        scene.cycles.device = "CPU"


def _camera(scene):
    cam_data = bpy.data.cameras.new("SpriteCam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("SpriteCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    return cam


def render_hero(
    hero,
    out_dir,
    anims,
    idle_action=None,
    views=tuple(VIEWS),
    size=256,
    figure_px=None,
    engine="BLENDER_WORKBENCH",
    light="STUDIO",
    forward="-Y",
):
    """Renders every view of the idle pose and of each animation.

    anims: {anim_name: (action_name, frame_count)}. Returns the list of written files.
    """
    scene = bpy.context.scene
    meshes, armature = _hero_objects(scene)
    figure_px = figure_px or round(size * 244 / 256)
    fwd = Vector(_FORWARD[forward])
    up = Vector((0, 0, 1))
    right = fwd.cross(up)  # the hero's own right-hand side

    # Scale and framing come from the idle pose and stay fixed for every frame.
    if idle_action:
        _set_action(armature, bpy.data.actions[idle_action])
        scene.frame_set(int(bpy.data.actions[idle_action].frame_range[0]))
    lo, hi = _world_bounds(meshes)
    height = hi.z - lo.z
    ortho = height * size / figure_px
    origin = armature.matrix_world.translation if armature else (lo + hi) / 2
    target = Vector((origin.x, origin.y, lo.z + ortho / 2))

    _setup_render(scene, size, engine, light)
    cam = _camera(scene)
    cam.data.ortho_scale = ortho
    cam.data.clip_start = 0.01
    cam.data.clip_end = height * 40

    def place(view):
        deg, side = VIEWS[view]
        a = math.radians(deg)
        direction = fwd * math.cos(a) + right * side * math.sin(a)
        cam.location = target + direction * height * 10
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

    written = []

    def shoot(path):
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        written.append(path)

    os.makedirs(out_dir, exist_ok=True)
    for v in views:
        place(v)
        shoot(os.path.join(out_dir, f"{hero}_view_{v}.png"))

    for anim, (action_name, count) in anims.items():
        action = bpy.data.actions[action_name]
        _set_action(armature, action)
        for f, frame in enumerate(_sample_frames(action, count, anim in LOOPING)):
            scene.frame_set(int(frame), subframe=frame - int(frame))
            for v in views:
                place(v)
                shoot(os.path.join(out_dir, f"{hero}_{anim}_{v}_{f}.png"))
    return written


def _turntable(scene, x, y, z):
    """Parents the scene's top-level meshes and armature to an empty that spins about Z.

    Rotating the turntable turns the hero in place (dir d faces d * 45 deg clockwise from
    screen-right) while the oblique camera and the world grid stay fixed.
    """
    pivot = bpy.data.objects.new("Turntable", None)
    scene.collection.objects.link(pivot)
    pivot.location = (x, y, z)
    for o in list(scene.objects):
        if o is not pivot and o.parent is None and o.type in {"MESH", "ARMATURE", "EMPTY"}:
            o.parent = pivot
            o.matrix_parent_inverse = pivot.matrix_world.inverted()
    return pivot


def _aim_oblique(cam, target, height):
    """Fixes the orthographic camera at OBLIQUE_ELEVATION_DEG above the ground, on the -y side.

    The camera looks toward +y so world +x is screen-right: the game's `ObliqueCamera.toScreen`
    maps x 1:1 to screen dx and its dir 0 (heading 0 = +x) faces screen-right, so the render must
    put +x on the right too (a camera at +y would mirror it).
    """
    a = math.radians(OBLIQUE_ELEVATION_DEG)
    view = Vector((0.0, math.cos(a), -math.sin(a)))  # camera -> target, looking toward +y
    cam.data.type = "ORTHO"
    cam.location = target - view * height * 10
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()


def _attach_gun(path, armature, bone, length=GUN_LENGTH, rot=GUN_ROT_DEG, offset=GUN_OFFSET):
    """Imports a .glb/.gltf weapon, normalises it and parents it to [bone] on [armature].

    A raw glTF weapon keeps its own (often 100x) transform, so the mesh is detached from the
    import's empty and its world transform is baked in. Its longest local axis is the barrel: it
    is scaled to [length] world units and rotated onto the bone's +Y (the direction the hand
    points), then [rot] degrees of extra tweak and [offset] in the bone's frame are applied.
    """
    if armature is None:
        raise RuntimeError("the gun needs an armature to hold it")
    before = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=path)
    imported = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    if not imported:
        raise RuntimeError(f"no mesh in the gun model: {path}")
    new_actions = [a for a in bpy.data.actions if a not in before]
    if len(imported) > 1 or new_actions:
        return _attach_gun_rig(list(bpy.context.selected_objects), armature, bone, length, rot, offset, new_actions)
    gun = imported[0]
    world = gun.matrix_world.copy()
    gun.parent = None
    gun.matrix_world = world
    gun.data.transform(world)  # bake the import transform (scale/rotation) into the mesh
    gun.matrix_world = Matrix.Identity(4)

    co = [v.co for v in gun.data.vertices]
    lo = Vector((min(c.x for c in co), min(c.y for c in co), min(c.z for c in co)))
    hi = Vector((max(c.x for c in co), max(c.y for c in co), max(c.z for c in co)))
    dims = hi - lo
    axis = max(range(3), key=lambda i: dims[i])  # the barrel's local axis
    fit = length / dims[axis] if dims[axis] else 1.0
    # Turn the barrel axis onto the bone's +Y; the hand's own axes come from the pose.
    turn = {
        0: Matrix.Rotation(math.radians(90), 4, "Z"),  # X -> Y
        1: Matrix.Identity(4),  # Y -> Y
        2: Matrix.Rotation(math.radians(-90), 4, "X"),  # Z -> Y
    }[axis]
    tweak = Euler(tuple(math.radians(a) for a in rot), "XYZ").to_matrix().to_4x4()
    basis = Matrix.Translation(Vector(offset)) @ tweak @ turn @ Matrix.Diagonal((fit, fit, fit, 1.0))

    for empty in [o for o in bpy.context.selected_objects if o.type == "EMPTY" and o.parent is None]:
        bpy.data.objects.remove(empty)  # the glTF import's RootNode, now childless
    gun.parent = armature
    gun.parent_type = "BONE"
    gun.parent_bone = bone
    gun.matrix_parent_inverse = Matrix.Identity(4)
    gun.matrix_basis = basis
    return gun


def gun_action_base_name(name):
    """A gun action's name without the importer's "Armature|" prefix or ".001" clash suffix."""
    name = name.split("|")[-1]
    head, dot, tail = name.rpartition(".")
    return head if dot and len(tail) == 3 and tail.isdigit() else name


def _action_fcurves(action, slot=None):
    """F-curves of [action] for [slot] (Blender 4.4+ layered actions, or the legacy list)."""
    layers = getattr(action, "layers", None)
    if layers:
        for layer in layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    if slot is None or bag.slot == slot:
                        yield from bag.fcurves
    elif hasattr(action, "fcurves"):
        yield from action.fcurves


class GunRig:
    """A multi-part weapon (body plus moving parts) under one holder empty parented to a bone.

    The weapon's actions are not left playing on the scene clock: pose(action, t) evaluates the
    named action at the fraction t of its frame range and writes each part's transform, so a gun
    action of any length plays across a hero clip of any length. pose(None) puts it at rest.
    """

    def __init__(self, holder, parts, actions=()):
        self.holder = holder
        self.parts = parts
        self.rest = {o.name: o.matrix_basis.copy() for o in parts}
        # The hero may own actions with the same names (both have "Fire"), so the importer gives
        # the gun's a ".001" suffix: look the gun's own actions up by their base name.
        self.actions = {gun_action_base_name(a.name): a for a in actions}

    def pose(self, action_name=None, t=0.0):
        for o in self.parts:
            o.matrix_basis = self.rest[o.name]
        if not action_name:
            return
        action = self.actions.get(action_name)
        if action is None:
            raise KeyError(f"the gun has no action {action_name!r}; it has {sorted(self.actions)}")
        start, end = action.frame_range
        frame = start + (end - start) * max(0.0, min(1.0, t))
        for o in self.parts:
            slot = None
            if getattr(action, "slots", None):
                slot = next((s for s in action.slots if s.name_display == o.name), None)
                if slot is None:
                    continue
            for fc in _action_fcurves(action, slot):
                prop = getattr(o, fc.data_path, None)
                if prop is None:
                    continue
                prop[fc.array_index] = fc.evaluate(frame)


def _attach_gun_rig(imported, armature, bone, length, rot, offset, actions=()):
    """Holds a multi-part glTF weapon: its parts keep their hierarchy under a holder empty.

    The weapon's own frame is kept (build_guns.py makes it grip-origin, barrel +Y, up +Z); the
    holder normalises the longest side to [length] like _attach_gun does for one mesh. Each part
    is put at rest (the importer leaves an action playing) and stops following the scene clock.
    """
    scene = bpy.context.scene
    parts = [o for o in imported if o.type == "MESH"]
    for o in imported:
        ad = o.animation_data
        if ad is None:
            continue
        if ad.action is not None:  # every build_guns action starts at rest: show its first frame
            action = ad.action
            slot = getattr(ad, "action_slot", None)
            for fc in _action_fcurves(action, slot):
                prop = getattr(o, fc.data_path, None)
                if prop is not None:
                    prop[fc.array_index] = fc.evaluate(action.frame_range[0])
        ad.action = None
        for track in list(ad.nla_tracks):
            ad.nla_tracks.remove(track)
    bpy.context.view_layer.update()

    lo = Vector((math.inf, math.inf, math.inf))
    hi = Vector((-math.inf, -math.inf, -math.inf))
    for o in parts:
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    dims = hi - lo
    axis = max(range(3), key=lambda i: dims[i])
    fit = length / dims[axis] if dims[axis] else 1.0
    turn = {
        0: Matrix.Rotation(math.radians(90), 4, "Z"),
        1: Matrix.Identity(4),
        2: Matrix.Rotation(math.radians(-90), 4, "X"),
    }[axis]
    tweak = Euler(tuple(math.radians(a) for a in rot), "XYZ").to_matrix().to_4x4()

    holder = bpy.data.objects.new("GunHolder", None)
    scene.collection.objects.link(holder)
    for o in imported:
        if o.parent is None:
            world = o.matrix_world.copy()
            o.parent = holder
            o.matrix_parent_inverse = Matrix.Identity(4)
            o.matrix_world = world  # the holder is still at identity here
    holder.parent = armature
    holder.parent_type = "BONE"
    holder.parent_bone = bone
    holder.matrix_parent_inverse = Matrix.Identity(4)
    holder.matrix_basis = Matrix.Translation(Vector(offset)) @ tweak @ turn @ Matrix.Diagonal((fit, fit, fit, 1.0))
    animated = [o for o in imported if o.type in {"MESH", "EMPTY"}]
    return GunRig(holder, animated, actions)


def fit_frame(ortho, half_u, v_lo, v_hi, size, margin):
    """Widens an orthographic frame of [ortho] world units so a figure fits with [margin] px spare.

    half_u: the figure's largest horizontal reach from the frame centre (world units, either side);
    v_lo/v_hi: its lowest and highest point relative to the centre. The centre may only move up or
    down (the hero stays horizontally centred), as little as possible. Returns (ortho, shift): the
    new ortho scale (never smaller) and how far up the centre moves (world units).
    """
    usable = (size - 2 * margin) / size
    ortho = max(ortho, 2 * half_u / usable, (v_hi - v_lo) / usable)
    return ortho, pan_into_frame(v_lo, v_hi, ortho * usable / 2)


def pan_into_frame(lo, hi, half):
    """The smallest move of a frame centre (at 0, reaching [half] either way) that holds [lo]..[hi];
    the span's middle when it is wider than the frame."""
    a, b = hi - half, lo + half  # every centre in [a, b] holds the span
    return (lo + hi) / 2 if a > b else min(max(0.0, a), b)


def _visible_points(scene):
    """World positions of every rendered mesh vertex (hero and held gun) at the current pose."""
    import numpy as np

    deps = bpy.context.evaluated_depsgraph_get()
    chunks = []
    for o in scene.objects:
        if o.type != "MESH" or o.hide_render:
            continue
        ev = o.evaluated_get(deps)
        me = ev.to_mesh()
        co = np.empty(len(me.vertices) * 3, np.float64)
        me.vertices.foreach_get("co", co)
        ev.to_mesh_clear()
        m = np.array(ev.matrix_world, np.float64)
        pts = co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
        chunks.append(pts)
    return np.concatenate(chunks) if chunks else np.zeros((0, 3))


def render_oblique(
    hero,
    out_dir,
    anims,
    idle_action=None,
    size=256,
    figure_px=None,
    engine="BLENDER_WORKBENCH",
    light="STUDIO",
    forward="-Y",
    gun=None,
    gun_bone=DEFAULT_GUN_BONE,
    gun_length=GUN_LENGTH,
    gun_rot=GUN_ROT_DEG,
    gun_offset=GUN_OFFSET,
    gun_anims=None,
    fit_anims=None,
    fit_margin=3,
    pan_anims=(),
    measure_only=False,
):
    """Renders every hero direction of the idle pose and of each animation at the oblique angle.

    anims: {anim_name: (action_name, frame_count)}. A cast clip's count must be even: the first
    half is the wind-up up to the release pose and the second half is the release (G18). The
    hero is turned on a turntable so direction d faces d * 45 deg clockwise from screen-right
    (the game's left-handed y-down view, so the model's heading is mirrored: -d * 45 deg), and
    files are named <hero>_<anim>_d<dir>_<frame>.png (see hero_sprite.dart).

    gun_anims: {anim_name: gun action name} for a multi-part gun (build_guns.py): that gun action
    plays stretched over the hero clip, e.g. {"fire": "Fire"} for the kick and muzzle flash. Every
    other clip shows the gun at rest.

    fit_anims: clip names whose every frame and direction must stay inside the frame with
    [fit_margin] px spare. When one would not, the frame widens (the figure renders smaller than
    [figure_px]) and pans up or down as little as needed. A FIT line gives the clips' reach and
    vertical span in px at the asked [figure_px]; a FRAMING line the figure px the frames really
    have and the feet row (px up from the frame's bottom edge to the ground point under the hero).
    measure_only stops there.

    pan_anims: clips (e.g. death, where the body falls a full length away) whose frames each slide
    the camera just enough to keep the whole figure inside the frame, instead of widening it: the
    body slides a little across the ground rather than leaving the frame.
    """
    scene = bpy.context.scene
    meshes, armature = _hero_objects(scene)
    figure_px = figure_px or round(size * 244 / 256)
    fwd = Vector(_FORWARD[forward])

    gun_rig = None
    if gun:
        held = _attach_gun(gun, armature, gun_bone, length=gun_length, rot=gun_rot, offset=gun_offset)
        gun_rig = held if isinstance(held, GunRig) else None
    gun_anims = dict(gun_anims or {})
    if gun_anims and gun_rig is None:
        raise RuntimeError("--gun-anim needs a multi-part gun with actions (see build_guns.py)")

    # Framing comes from the idle pose at rest and stays fixed for every direction and frame.
    if idle_action:
        _set_action(armature, bpy.data.actions[idle_action])
        scene.frame_set(int(bpy.data.actions[idle_action].frame_range[0]))
    lo, hi = _world_bounds(meshes)
    height = hi.z - lo.z
    ortho = height * size / figure_px
    origin = armature.matrix_world.translation if armature else (lo + hi) / 2
    target = Vector((origin.x, origin.y, lo.z + height / 2))

    _setup_render(scene, size, engine, light)
    cam = _camera(scene)
    cam.data.ortho_scale = ortho
    cam.data.clip_start = 0.01
    cam.data.clip_end = height * 40
    _aim_oblique(cam, target, height)

    turntable = _turntable(scene, origin.x, origin.y, lo.z)
    rest_deg = math.degrees(math.atan2(fwd.y, fwd.x))

    written = []

    def face(dir_index):
        # The game's oblique view is left-handed (y down), so world +x is screen-right and a
        # heading of g faces screen-right at g=0. The render reaches that by turning the model to
        # the mirrored heading: dir d's d*45 deg clockwise becomes -d*45 deg from the -y rest.
        turntable.rotation_euler = (0, 0, math.radians(-oblique_heading_deg(dir_index) - rest_deg))

    bpy.context.view_layer.update()
    cam_right = cam.matrix_world.to_3x3().col[0].normalized()
    cam_up = cam.matrix_world.to_3x3().col[1].normalized()
    if fit_anims:
        import numpy as np

        half_u, v_lo, v_hi = 0.0, math.inf, -math.inf
        r = np.array(cam_right, np.float64)
        u = np.array(cam_up, np.float64)
        t = np.array(target, np.float64)
        for anim in fit_anims:
            if anim not in anims:
                continue
            action_name, count = anims[anim]
            action = bpy.data.actions[action_name]
            _set_action(armature, action)
            start, end = action.frame_range
            for frame in _sample_frames(action, count, anim in LOOPING):
                scene.frame_set(int(frame), subframe=frame - int(frame))
                if gun_rig is not None:
                    gun_rig.pose(gun_anims.get(anim), (frame - start) / (end - start) if end > start else 0.0)
                for dir_index in range(8):
                    face(dir_index)
                    bpy.context.view_layer.update()
                    p = _visible_points(scene) - t
                    pu, pv = p @ r, p @ u
                    half_u = max(half_u, float(np.abs(pu).max()))
                    v_lo, v_hi = min(v_lo, float(pv.min())), max(v_hi, float(pv.max()))
        if gun_rig is not None:
            gun_rig.pose(None)
        nominal = ortho
        ortho, shift = fit_frame(ortho, half_u, v_lo, v_hi, size, fit_margin)
        target = target + cam_up * shift
        cam.data.ortho_scale = ortho
        _aim_oblique(cam, target, height)
        bpy.context.view_layer.update()
        print(f"FIT {hero}: reach {half_u / nominal * size:.1f}px, v {v_lo / nominal * size:.1f}.."
              f"{v_hi / nominal * size:.1f}px at the nominal frame; ortho x{ortho / nominal:.3f}, pan {shift / ortho * size:.1f}px")
    ground = Vector((origin.x, origin.y, lo.z))
    feet_px = size / 2 + (ground - target).dot(cam_up) / ortho * size
    real_px = height * size / ortho
    print(f"FRAMING {hero}: size {size} figure_px {real_px:.1f} asked {figure_px} feet_px {feet_px:.1f}")
    if measure_only:
        return written

    base_cam = cam.location.copy()

    def pan(margin_px):
        """Slides the camera so the current pose fits the frame (a fallen body stays whole)."""
        import numpy as np

        bpy.context.view_layer.update()
        p = _visible_points(scene) - np.array(target, np.float64)
        pu, pv = p @ np.array(cam_right, np.float64), p @ np.array(cam_up, np.float64)
        half = ortho * (size - 2 * margin_px) / size / 2
        su = pan_into_frame(float(pu.min()), float(pu.max()), half)
        sv = pan_into_frame(float(pv.min()), float(pv.max()), half)
        cam.location = base_cam + cam_right * su + cam_up * sv

    def shoot(name):
        path = os.path.join(out_dir, name)
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        written.append(path)

    os.makedirs(out_dir, exist_ok=True)
    for anim, (action_name, count) in anims.items():
        if anim in CAST_ANIMS:
            split_cast_frames(count)  # refuses an odd count before rendering anything
        action = bpy.data.actions[action_name]
        _set_action(armature, action)
        frames = _sample_frames(action, count, anim in LOOPING)
        start, end = action.frame_range
        for dir_index in range(8):
            face(dir_index)
            for f, frame in enumerate(frames):
                scene.frame_set(int(frame), subframe=frame - int(frame))
                if gun_rig is not None:
                    t = (frame - start) / (end - start) if end > start else 0.0
                    gun_rig.pose(gun_anims.get(anim), t)
                if anim in pan_anims:
                    pan(fit_margin)
                shoot(oblique_sprite_name(hero, anim, dir_index, f))
                cam.location = base_cam
    if gun_rig is not None:
        gun_rig.pose(None)
    return written


def _parse(argv):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--model", help=".blend/.glb/.gltf/.fbx to load (omit when Blender already opened it)")
    p.add_argument("--hero", required=True, help="file prefix, e.g. vex or rook")
    p.add_argument("--out", default="app/assets/art")
    p.add_argument("--idle", help="action used for the idle views and for framing")
    p.add_argument("--anim", action="append", default=[], help="name=Action:frames, e.g. run=Run:6")
    p.add_argument("--views", default="0,1,2,3,4,5,6,7", help="comma list; 0-4 only to mirror the left side in game")
    p.add_argument("--size", type=int, default=256)
    p.add_argument("--figure-px", type=int, help="idle figure height in px (default size*244/256); smaller leaves room for a wide hero")
    p.add_argument("--engine", default="BLENDER_WORKBENCH", choices=["BLENDER_WORKBENCH", "BLENDER_EEVEE", "CYCLES"])
    p.add_argument("--light", default="STUDIO", choices=["STUDIO", "FLAT", "MATCAP"])
    p.add_argument("--forward", default="-Y", choices=list(_FORWARD))
    p.add_argument("--oblique", action="store_true", help="render the 2.5D 8-direction sprites (Task 16)")
    p.add_argument("--hide", default="", help="comma list of mesh object names to leave out of the render (the model's own weapons)")
    p.add_argument("--gun", help=".glb/.gltf weapon to parent to --gun-bone (oblique only)")
    p.add_argument("--gun-bone", default=DEFAULT_GUN_BONE, help="bone the gun is held in (oblique only)")
    p.add_argument("--gun-length", type=float, default=GUN_LENGTH, help="barrel length in world units")
    p.add_argument("--gun-rot", default=",".join(str(a) for a in GUN_ROT_DEG), help="extra gun rotation in the bone frame, degrees X,Y,Z")
    p.add_argument("--gun-offset", default=",".join(str(a) for a in GUN_OFFSET), help="gun offset in the bone frame, X,Y,Z")
    p.add_argument("--gun-anim", action="append", default=[], help="anim=GunAction: play a multi-part gun's action over a hero clip, e.g. fire=Fire")
    p.add_argument("--fit", default="", help="comma list of clips that must not touch the frame edge (oblique only); the frame widens to fit them")
    p.add_argument("--fit-margin", type=int, default=3, help="px kept free around the fitted clips")
    p.add_argument("--pan", default="", help="comma list of clips whose frames pan to keep the whole figure in frame (oblique only), e.g. death")
    p.add_argument("--measure", action="store_true", help="print the FIT/FRAMING lines and render nothing (oblique only)")
    return p.parse_args(argv)


def main(argv):
    args = _parse(argv)
    if args.model:
        load_model(args.model)
    for name in filter(None, args.hide.split(",")):
        obj = bpy.data.objects.get(name)
        if obj is not None:
            obj.hide_render = True
            obj.hide_viewport = True
    anims = {}
    for spec in args.anim:
        name, rest = spec.split("=", 1)
        action, count = rest.rsplit(":", 1)
        anims[name] = (action, int(count))
    if args.oblique:
        files = render_oblique(
            args.hero,
            args.out,
            anims,
            idle_action=args.idle,
            size=args.size,
            figure_px=args.figure_px,
            engine=args.engine,
            light=args.light,
            forward=args.forward,
            gun=args.gun,
            gun_bone=args.gun_bone,
            gun_length=args.gun_length,
            gun_rot=tuple(float(a) for a in args.gun_rot.split(",")),
            gun_offset=tuple(float(a) for a in args.gun_offset.split(",")),
            gun_anims=dict(spec.split("=", 1) for spec in args.gun_anim),
            fit_anims=[a for a in args.fit.split(",") if a],
            fit_margin=args.fit_margin,
            pan_anims=[a for a in args.pan.split(",") if a],
            measure_only=args.measure,
        )
    else:
        files = render_hero(
            args.hero,
            args.out,
            anims,
            idle_action=args.idle,
            views=[int(v) for v in args.views.split(",")],
            size=args.size,
            figure_px=args.figure_px,
            engine=args.engine,
            light=args.light,
            forward=args.forward,
        )
    print(f"wrote {len(files)} sprites to {args.out}")


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:])
