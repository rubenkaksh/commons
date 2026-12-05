"""Shared helpers for turning a third-party rigged character into a Vidanta hero model.

Used by build_new_heroes.py (and build_guns.py for the palette). Run inside Blender 4.4+/5.x.

The steps every hero goes through:
  load_source   import the .glb/.blend into an empty scene and drop importer helpers
  bake          sample a source clip frame by frame into bone-local (loc, quat, scale) samples;
                this keeps constraint/IK motion, so constraints can be removed afterwards
  normalise     turn the hero to face -Y, scale it to a height, stand it on z=0 at the origin,
                and make every mesh skinned to the rig (bone-parented rigid parts included)
  Palette       one swatch texture + one material (Closest), so Workbench and glTF match
  Poser         key new clips as rotations/moves on top of a sampled base pose
  write_action  write samples as a quaternion action the sprite renderer and glTF use
  add_slot      a non-deforming gun bone whose tail is the grip and +Y the barrel in the aim pose
  export        save <hero>.blend and <hero>.glb (export_animation_mode ACTIONS)
"""

import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

FPS = 24
SWATCH = 4


def srgb(c):
    """Linear 0..1 -> sRGB 0..255."""
    c = max(0.0, min(1.0, c))
    v = c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
    return int(round(v * 255))


def material_rgb(mat):
    """A material's base colour as sRGB 0..255 (Principled BSDF default value)."""
    if mat is None or not mat.use_nodes:
        return tuple(srgb(c) for c in (mat.diffuse_color[:3] if mat else (0.8, 0.8, 0.8)))
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        return (204, 204, 204)
    return tuple(srgb(c) for c in bsdf.inputs["Base Color"].default_value[:3])


def material_image(mat):
    if mat is None or not mat.use_nodes:
        return None
    return next((n.image for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)


class Palette:
    """Swatch image; uv(rgb) returns the centre of rgb's swatch, adding it if new."""

    def __init__(self, grid=16):
        self.grid = grid
        self.colours = {}

    def uv(self, rgb):
        rgb = tuple(int(max(0, min(255, round(c)))) for c in rgb)
        if rgb not in self.colours:
            self.colours[rgb] = len(self.colours)
        i = self.colours[rgb]
        if i >= self.grid * self.grid:
            raise RuntimeError("palette full")
        size = self.grid * SWATCH
        return ((i % self.grid + 0.5) * SWATCH / size, (i // self.grid + 0.5) * SWATCH / size)

    def material(self, name):
        size = self.grid * SWATCH
        px = np.zeros((size, size, 4), dtype=np.float32)
        px[..., 3] = 1
        for rgb, i in self.colours.items():
            x, y = (i % self.grid) * SWATCH, (i // self.grid) * SWATCH
            px[y:y + SWATCH, x:x + SWATCH, :3] = np.array(rgb) / 255
        img = bpy.data.images.new(name + "_palette", size, size)
        img.pixels.foreach_set(px.ravel())
        img.pack()
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Roughness"].default_value = 0.8
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        tex.interpolation = "Closest"
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        return mat


def face_source_colours(obj):
    """{poly index: source sRGB} from each face's material colour, or its texture texel."""
    me = obj.data
    out = {}
    cache = {}
    uv = me.uv_layers.active.data if me.uv_layers else None
    for p in me.polygons:
        mat = me.materials[p.material_index] if me.materials else None
        img = material_image(mat)
        if img is not None and uv is not None:
            if img.name not in cache:
                w, h = img.size
                cache[img.name] = (np.array(img.pixels[:], np.float32).reshape(h, w, 4), w, h)
            px, w, h = cache[img.name]
            u = sum(uv[li].uv.x for li in p.loop_indices) / p.loop_total
            v = sum(uv[li].uv.y for li in p.loop_indices) / p.loop_total
            c = px[min(h - 1, max(0, int((v % 1) * h))), min(w - 1, max(0, int((u % 1) * w)))]
            out[p.index] = tuple(int(round(x * 255)) for x in c[:3])  # image pixels are sRGB bytes
        else:
            out[p.index] = material_rgb(mat)
    return out


def recolour(meshes, name, colour_of_face):
    """Gives every mesh one palette material; colour_of_face(obj, poly, src_rgb, mat_name) -> rgb."""
    palette = Palette()
    plan = []
    for o in meshes:
        src = face_source_colours(o)
        names = [m.name.split(".")[0] if m else "" for m in o.data.materials]
        cols = []
        for p in o.data.polygons:
            mname = names[p.material_index] if names else ""
            cols.append(colour_of_face(o, p, src[p.index], mname))
        plan.append((o, cols))
        for c in cols:
            palette.uv(c)
    mat = palette.material(name)
    for o, cols in plan:
        me = o.data
        me.materials.clear()
        me.materials.append(mat)
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
        while len(me.uv_layers) > 1:
            me.uv_layers.remove(me.uv_layers[1 if me.uv_layers.active_index == 0 else 0])
        layer = me.uv_layers.active.data
        for p, c in zip(me.polygons, cols):
            p.material_index = 0
            p.use_smooth = False
            uv = palette.uv(c)
            for li in p.loop_indices:
                layer[li].uv = uv
        for attr in [a for a in me.color_attributes]:
            me.color_attributes.remove(attr)
    return palette


def fcurves(action, slot=None):
    """F-curves of an action (Blender 4.4+ slotted layers, or the legacy list)."""
    layers = getattr(action, "layers", None)
    if layers:
        for layer in layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    if slot is None or bag.slot == slot:
                        yield from bag.fcurves
    elif hasattr(action, "fcurves"):
        yield from action.fcurves


# ---------------------------------------------------------------- loading and baking


def load_source(path):
    """Opens a .blend or imports a .glb into an empty scene; returns the (single) armature."""
    ext = os.path.splitext(path)[1].lower()
    if ext == ".blend":
        bpy.ops.wm.open_mainfile(filepath=os.path.abspath(path))
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))
    scene = bpy.context.scene
    for o in list(scene.objects):
        if o.type in {"CAMERA", "LIGHT"} or o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o)
    for o in list(scene.objects):  # childless importer empties (bone shapes, *_end markers)
        if o.type == "EMPTY" and not o.children:
            bpy.data.objects.remove(o)
    rigs = [o for o in scene.objects if o.type == "ARMATURE"]
    if len(rigs) != 1:
        raise RuntimeError(f"expected one armature in {path}, found {[r.name for r in rigs]}")
    rig = rigs[0]
    if rig.animation_data is None:
        rig.animation_data_create()
    for t in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(t)
    scene.render.fps = FPS
    return rig


def set_action(obj, action):
    ad = obj.animation_data or obj.animation_data_create()
    ad.action = action
    if hasattr(ad, "action_slot") and action is not None and ad.action_slot is None and action.slots:
        ad.action_slot = action.slots[0]


def find_action(name):
    """An action by exact name, or by the part after the importer's 'Armature|' prefix."""
    if name in bpy.data.actions:
        return bpy.data.actions[name]
    for a in bpy.data.actions:
        if a.name.split("|")[-1] == name:
            return a
    raise KeyError(f"no source action {name!r}; have {[a.name for a in bpy.data.actions]}")


def bake(rig, action_name, f0=None, f1=None, step=1.0):
    """Samples a source clip into a list of {bone: (loc, quat, scale)} bone-local poses.

    The pose is read after constraints (IK) are evaluated, so it is the visual pose.
    """
    scene = bpy.context.scene
    action = find_action(action_name)
    set_action(rig, action)
    a0, a1 = action.frame_range
    f0 = a0 if f0 is None else f0
    f1 = a1 if f1 is None else f1
    samples = []
    f = f0
    while f <= f1 + 1e-6:
        scene.frame_set(int(math.floor(f)), subframe=f - math.floor(f))
        s = {}
        for pb in rig.pose.bones:
            m = rig.convert_space(pose_bone=pb, matrix=pb.matrix, from_space="POSE", to_space="LOCAL")
            loc, q, sc = m.decompose()
            s[pb.name] = (loc, q, sc)
        samples.append(s)
        f += step
    return samples


def strip_animation(rig, keep_meshes=()):
    """Removes constraints, every action and NLA track (after baking)."""
    for pb in rig.pose.bones:
        for c in list(pb.constraints):
            pb.constraints.remove(c)
    ad = rig.animation_data
    ad.action = None
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = Matrix.Identity(4)


def apply_mesh_modifiers(obj, keep=("ARMATURE",)):
    """Applies every modifier except [keep] types into the mesh data (e.g. a Mirror)."""
    others = [m for m in obj.modifiers if m.type not in keep]
    if not others:
        return
    kept = [m for m in obj.modifiers if m.type in keep]
    for m in kept:
        m.show_viewport = False
    deps = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(deps)
    me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=deps)
    old = obj.data
    obj.data = me
    for m in others:
        obj.modifiers.remove(m)
    for m in kept:
        m.show_viewport = True
    if old.users == 0:
        bpy.data.meshes.remove(old)


def _edit(rig):
    bpy.context.view_layer.objects.active = rig
    for o in bpy.context.selected_objects:
        o.select_set(False)
    rig.select_set(True)
    # With X-mirror editing on (Thola's rig), every edit to a .L/.R bone is repeated on its
    # mirror, so a transform applied to both sides lands twice.
    rig.data.use_mirror_x = False
    bpy.ops.object.mode_set(mode="EDIT")
    return rig.data.edit_bones


def _object_mode():
    bpy.ops.object.mode_set(mode="OBJECT")


def normalise(rig, meshes, forward=(0, -1, 0), height=None, scale=None, centre="origin"):
    """Faces the hero to -Y, scales it to [height] (rest pose) or by [scale], feet on z=0.

    centre="origin" puts the rig origin on the z axis; "bounds" puts the rest-pose mesh bounds
    there instead (for a source whose origin is off the body, which would orbit the turntable).

    Bakes every mesh's world transform into its data and skins bone-parented rigid parts to their
    bone, so the rig and all meshes end with identity transforms. Returns the factor bone-local
    translations must be multiplied by (the rig's world scale times the new scale).
    """
    scene = bpy.context.scene
    rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    worlds = {o.name: o.matrix_world.copy() for o in meshes}
    deps = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in meshes:
        ev = o.evaluated_get(deps)
        me = ev.to_mesh()
        pts += [ev.matrix_world @ v.co for v in me.vertices]
        ev.to_mesh_clear()
    f = Vector(forward).normalized()
    turn = math.atan2(-1, 0) - math.atan2(f.y, f.x)
    R = Matrix.Rotation(turn, 4, "Z")
    pts = [R @ p for p in pts]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    S = height / (hi.z - lo.z) if height else (scale or 1.0)
    origin = R @ rig.matrix_world.translation if centre == "origin" else (lo + hi) / 2
    shift = Vector((-origin.x * S, -origin.y * S, -lo.z * S))
    fix = Matrix.Translation(shift) @ Matrix.Diagonal((S, S, S, 1)) @ R

    for o in meshes:
        bone = o.parent_bone if o.parent_type == "BONE" else None
        o.parent = None
        o.data.transform(fix @ worlds[o.name])
        o.matrix_world = Matrix.Identity(4)
        if bone:
            vg = o.vertex_groups.get(bone) or o.vertex_groups.new(name=bone)
            vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
            for other in list(o.vertex_groups):
                if other.name != bone:
                    o.vertex_groups.remove(other)
        if not any(m.type == "ARMATURE" for m in o.modifiers):
            o.modifiers.new("Armature", "ARMATURE")
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.object = rig

    bones_fix = fix @ rig.matrix_world
    s_total = bones_fix.to_scale()[0]
    rig.parent = None
    ebs = _edit(rig)
    # A connected child's head is its parent's tail: transforming the parent moves it, so
    # transform each bone once with the links undone, then restore them.
    connected = {eb.name: eb.use_connect for eb in ebs}
    for eb in ebs:
        eb.use_connect = False
    for eb in ebs:
        eb.transform(bones_fix, scale=True, roll=True)
    for eb in ebs:
        eb.use_connect = connected[eb.name]
    _object_mode()
    rig.matrix_world = Matrix.Identity(4)
    for o in meshes:
        o.parent = rig
        o.matrix_parent_inverse = Matrix.Identity(4)
        o.matrix_world = Matrix.Identity(4)
    rig.data.pose_position = "POSE"
    bpy.context.view_layer.update()
    return s_total


def scale_samples(samples, k):
    return [{b: (loc * k, q, sc) for b, (loc, q, sc) in s.items()} for s in samples]


# ---------------------------------------------------------------- authoring


def smooth(t, a=0.0, b=1.0):
    """0 before a, 1 after b, smoothstep between."""
    if b <= a:
        return 1.0 if t >= b else 0.0
    x = max(0.0, min(1.0, (t - a) / (b - a)))
    return x * x * (3 - 2 * x)


def bump(t, a, peak, b):
    """0 at a, 1 at peak, 0 at b (smooth), 0 outside."""
    if t <= a or t >= b:
        return 0.0
    return smooth(t, a, peak) if t <= peak else 1.0 - smooth(t, peak, b)


class Poser:
    """Edits the rig's pose bone by bone in armature space and reads it back as a sample."""

    def __init__(self, rig):
        self.rig = rig
        for pb in rig.pose.bones:
            pb.rotation_mode = "QUATERNION"

    def load(self, sample):
        for pb in self.rig.pose.bones:
            loc, q, sc = sample.get(pb.name, (Vector(), Quaternion(), Vector((1, 1, 1))))
            pb.location, pb.rotation_quaternion, pb.scale = loc, q, sc
        return self

    def matrix(self, name):
        bpy.context.view_layer.update()
        return self.rig.pose.bones[name].matrix.copy()

    def _set(self, name, P):
        bpy.context.view_layer.update()
        pb = self.rig.pose.bones[name]
        pb.matrix_basis = self.rig.convert_space(pose_bone=pb, matrix=P, from_space="POSE", to_space="LOCAL")

    def rot(self, name, axis, deg, pivot=None):
        """Turns bone [name] by deg about an armature-space axis through its head (or pivot)."""
        if abs(deg) < 1e-6:
            return self
        P = self.matrix(name)
        h = Vector(pivot) if pivot is not None else P.translation.copy()
        R = Matrix.Rotation(math.radians(deg), 4, Vector(axis).normalized())
        self._set(name, Matrix.Translation(h) @ R @ Matrix.Translation(-h) @ P)
        return self

    def move(self, name, offset):
        if Vector(offset).length < 1e-9:
            return self
        P = self.matrix(name)
        self._set(name, Matrix.Translation(Vector(offset)) @ P)
        return self

    def aim(self, name, direction, weight=1.0):
        """Swings bone [name] (about its head) so its +Y points along direction, by weight."""
        if weight <= 1e-6:
            return self
        P = self.matrix(name)
        y = P.col[1].xyz.normalized()
        q = y.rotation_difference(Vector(direction).normalized())
        q = Quaternion().slerp(q, weight)
        h = P.translation.copy()
        self._set(name, Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ P)
        return self

    def capture(self):
        return {pb.name: (pb.location.copy(), pb.rotation_quaternion.copy(), pb.scale.copy())
                for pb in self.rig.pose.bones}


def author(rig, frames, base, ops):
    """Builds a clip of [frames] samples: base(t) gives the starting sample, ops(poser, t) edits it."""
    p = Poser(rig)
    out = []
    for k in range(frames):
        t = k / (frames - 1) if frames > 1 else 0.0
        p.load(base(t))
        ops(p, t)
        out.append(p.capture())
    return out


def sample_at(samples, t, loop=False):
    """The sample at fraction t of a baked clip (nearest-lower frame blended with the next)."""
    n = len(samples)
    if n == 1:
        return samples[0]
    x = t * (n if loop else n - 1)
    i = int(math.floor(x))
    w = x - i
    a = samples[i % n] if loop else samples[min(i, n - 1)]
    b = samples[(i + 1) % n] if loop else samples[min(i + 1, n - 1)]
    if w < 1e-6:
        return a
    out = {}
    for name, (la, qa, sa) in a.items():
        lb, qb, sb = b[name]
        if qa.dot(qb) < 0:
            qb = -qb
        out[name] = (la.lerp(lb, w), qa.slerp(qb, w), sa.lerp(sb, w))
    return out


def blend(a, b, w, bones=None):
    """Sample a blended toward b by w (only [bones] if given)."""
    out = dict(a)
    for name in (bones or b.keys()):
        if name not in a or name not in b:
            continue
        la, qa, sa = a[name]
        lb, qb, sb = b[name]
        if qa.dot(qb) < 0:
            qb = -qb
        out[name] = (la.lerp(lb, w), qa.slerp(qb, w), sa.lerp(sb, w))
    return out


def write_action(rig, name, samples, start=1):
    """Writes samples as action [name] (quaternion keys, one per frame from [start])."""
    if name in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions[name])
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    ad = rig.animation_data or rig.animation_data_create()
    ad.action = act
    if hasattr(ad, "action_slot"):
        slot = act.slots.new(id_type="OBJECT", name=rig.name)
        ad.action_slot = slot
    n = len(samples)
    frames = [start + i for i in range(n)]
    rest = (Vector(), Quaternion(), Vector((1, 1, 1)))
    samples = [{pb.name: s.get(pb.name, rest) for pb in rig.pose.bones} for s in samples]
    for pb in rig.pose.bones:
        b = pb.name
        locs = [s[b][0] for s in samples]
        quats = []
        prev = None
        for s in samples:
            q = s[b][1].normalized()
            if prev is not None and q.dot(prev) < 0:
                q = -q
            quats.append(q)
            prev = q
        scls = [s[b][2] for s in samples]
        for path, values, width in (("location", locs, 3), ("rotation_quaternion", quats, 4), ("scale", scls, 3)):
            dp = f'pose.bones["{b}"].{path}'
            for i in range(width):
                fc = act.fcurve_ensure_for_datablock(rig, dp, index=i, group_name=b)
                fc.keyframe_points.add(n)
                co = []
                for f, v in zip(frames, values):
                    co += [f, v[i]]
                fc.keyframe_points.foreach_set("co", co)
                for kp in fc.keyframe_points:
                    kp.interpolation = "LINEAR"
                fc.update()
    return act


def add_slot(rig, parent, aim_sample, grip, forward=(0, -1, 0), up=(0, 0, 1), name="handslot.r", length=0.1):
    """Adds a non-deforming bone under [parent] whose tail sits at [grip] in the aim pose.

    In that pose its +Y points along [forward] (the barrel) and +Z along [up], so a gun built
    grip-origin / barrel +Y / up +Z (build_guns.py) can be held with --gun-rot 0,0,0.
    """
    p = Poser(rig).load(aim_sample)
    hand_pose = p.matrix(parent)
    hand_rest = rig.data.bones[parent].matrix_local.copy()
    y = Vector(forward).normalized()
    z = Vector(up)
    z = (z - y * z.dot(y)).normalized()
    x = y.cross(z)
    D = Matrix((x, y, z)).transposed().to_4x4()
    D.translation = Vector(grip) - y * length
    slot_rest = hand_rest @ hand_pose.inverted() @ D
    ebs = _edit(rig)
    if name in ebs:
        ebs.remove(ebs[name])
    eb = ebs.new(name)
    eb.head = (0, 0, 0)
    eb.tail = (0, length, 0)
    eb.matrix = slot_rest
    eb.parent = ebs[parent]
    eb.use_deform = False
    _object_mode()
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return name


def pose_bounds(rig, meshes, sample):
    Poser(rig).load(sample)
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    lo = Vector((math.inf,) * 3)
    hi = Vector((-math.inf,) * 3)
    for o in meshes:
        ev = o.evaluated_get(deps)
        for c in ev.bound_box:
            p = ev.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, p))
            hi = Vector(map(max, hi, p))
    return lo, hi


def export(rig, out_dir, hero, idle="Idle"):
    """Saves <hero>.blend and <hero>.glb with every action (Idle active)."""
    scene = bpy.context.scene
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    set_action(rig, bpy.data.actions[idle])
    ad = rig.animation_data
    if hasattr(ad, "action_slot"):
        ad.action_slot = bpy.data.actions[idle].slots[0]
    scene.frame_start = 1
    scene.frame_end = max(int(a.frame_range[1]) for a in bpy.data.actions)
    scene.frame_set(1)
    os.makedirs(out_dir, exist_ok=True)
    blend = os.path.abspath(os.path.join(out_dir, f"{hero}.blend"))
    bpy.context.preferences.filepaths.save_version = 0  # no .blend1 backups
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(os.path.join(out_dir, f"{hero}.glb")),
        export_format="GLB",
        export_animation_mode="ACTIONS",
    )
    return blend
