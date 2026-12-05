"""Build the hero gun models (art/models/<gun>.glb and .blend) from Quaternius CC0 weapons.

Each gun is normalised so every hero can hold it the same way:
  * origin at the grip (where the hand closes), barrel along +Y (muzzle at +Y), up +Z;
  * the longest side is LENGTH world units (the size it has in a KayKit-scale hero's hand);
  * one palette-texture material (Closest filtering), so Workbench and glTF both show it flat;
  * parts that move are their own objects under the body: Magazine (rifle), Pump (shotgun),
    Drum (grenade launcher), Emitter (ray gun) and Flash (a muzzle-flash mesh, scale 0 at rest).

Actions (one glTF animation each, keyed on the parts that move; 24 fps). Every action starts
and ends at rest (frame 1 is the rest pose, flash hidden), so a player can reset the gun by
showing any action's first frame:
  Recoil 10 frames   the body kicks back and up (peak frames 3-4), then settles.
  Fire   10 frames   Recoil plus the flash (on for frames 2-4, STEP keys) and the gun's own
                     action: shotgun pump, launcher drum turns one chamber, ray-gun emitter pulse.
  Reload 24 frames   rifle magazine drops out and back in; shotgun double pump; launcher drum
                     spins a full turn.
  Charge 24 frames   ray gun only: the emitter pulses three times.

Sources (poly.pizza ids, all Quaternius, CC0) are passed in as a folder of <id>.glb files:
  blender -b --python tools/art/build_guns.py -- --src path/to/guns --out art/models [--gun rifle]
"""

import argparse
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

FPS = 24

# Per gun: source id, muzzle direction and up in the imported (Z-up) frame, the grip point there,
# the normalised length, the face colours and how the moving part is picked out.
GUNS = {
    "rifle": dict(
        src="j40c8VDdAQ",  # Scifi Assault Rifle
        muzzle=(1, 0, 0), up=(0, 0, 1), grip=(-0.16, 0.0, 0.02), length=0.95, chunk=1.35,
        colours={"Grey": (58, 62, 66), "Black": (30, 31, 34), "Main": (236, 164, 44), "White": (150, 156, 160)},
        part="Magazine", part_from="object:Magazine",
        flash=((255, 252, 220), (255, 196, 64)),
    ),
    "shotgun": dict(
        src="MHv3uOV6ja",  # Shotgun (short stock, pump action)
        muzzle=(1, 0, 0), up=(0, 0, 1), grip=(0.2, 0.0, 0.08), length=0.9, chunk=1.7,
        colours={"Metal": (104, 110, 118), "Black": (40, 42, 46), "Wood": (150, 94, 56), "DarkMetal": (64, 68, 74)},
        part="Pump", part_from="material:Wood:x>2.4",
        flash=((255, 252, 220), (255, 196, 64)),
    ),
    "grenade_launcher": dict(
        src="ZKvWhvu4tV",  # Grenade Launcher (drum)
        muzzle=(-1, 0, 0), up=(0, 0, 1), grip=(0.42, 0.0, -0.08), length=0.75,
        colours=None,  # vertex colours carry this model's colours
        tint={"Grey2": (214, 168, 36)},  # the drum bands in Blitz's hazard yellow
        part="Drum", part_from="islands:x-0.39:0.07",
        flash=((255, 250, 210), (255, 176, 52)),
    ),
    "ray_gun": dict(
        src="DIcib0mihf",  # Ray Gun
        muzzle=(0, 1, 0), up=(0, 0, 1), grip=(0.0, 0.1, 0.25), length=0.55,
        colours={"Main2": (236, 240, 240), "Main": (24, 150, 150), "Detail": (40, 72, 78), "Muzzle": (96, 244, 228)},
        part="Emitter", part_from="material:Muzzle",
        flash=((220, 255, 250), (64, 232, 220)),
    ),
}

SWATCH, GRID = 4, 16


def srgb(c):
    """Linear 0..1 -> sRGB 0..255."""
    c = max(0.0, min(1.0, c))
    v = c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
    return int(round(v * 255))


class Palette:
    """Swatch image; uv(rgb) returns the centre of rgb's swatch, adding it if new."""

    def __init__(self, grid=GRID):
        self.grid = grid
        self.colours = {}

    def uv(self, rgb):
        rgb = tuple(int(c) for c in rgb)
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
        img = bpy.data.images.new(name, size, size)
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


def paint(obj, palette, colour_of_face):
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    layer = me.uv_layers.active.data
    for p in me.polygons:
        uv = palette.uv(colour_of_face(p))
        for li in p.loop_indices:
            layer[li].uv = uv


def _clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def _frame(muzzle, up, grip, pts, length, chunk=1.0):
    """Matrix taking the imported frame to gun space (grip origin, +Y muzzle, +Z up, normalised).

    [chunk] thickens the cross-section (X and Z) so a slim real-world gun still reads as a gun at
    sprite size next to the chibi heroes.
    """
    y = Vector(muzzle).normalized()
    z = Vector(up).normalized()
    x = y.cross(z)
    rot = Matrix((x, y, z)).to_4x4()  # rows: world -> gun axes
    local = [rot @ (p - Vector(grip)) for p in pts]
    dims = [max(p[i] for p in local) - min(p[i] for p in local) for i in range(3)]
    s = length / max(dims)
    return Matrix.Diagonal((s * chunk, s, s * chunk, 1)) @ rot @ Matrix.Translation(-Vector(grip))


def _separate(obj, select, name):
    """Moves the faces select(bm_face) returns True for into a new object called name."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    keep = bmesh.new()
    keep.from_mesh(obj.data)
    out = [f for f in bm.faces if not select(f)]
    bmesh.ops.delete(bm, geom=out, context="FACES")
    gone = [f for f in keep.faces if select(f)]
    bmesh.ops.delete(keep, geom=gone, context="FACES")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    keep.to_mesh(obj.data)
    bm.free()
    keep.free()
    part = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(part)
    return part


def _islands(bm):
    """Face islands (lists of faces joined by shared vertices)."""
    seen, out = set(), []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, isl = [f], []
        seen.add(f.index)
        while stack:
            g = stack.pop()
            isl.append(g)
            for v in g.verts:
                for h in v.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        out.append(isl)
    return out


def _recentre(obj, pivot):
    """Moves obj's origin to pivot (in its own coordinates) without moving the mesh."""
    obj.data.transform(Matrix.Translation(-pivot))
    obj.matrix_world = obj.matrix_world @ Matrix.Translation(pivot)


def build_flash_mesh(tip, length, colours, palette, material):
    """A four-point star of crossed quads plus a small burst cone, in gun space at the muzzle."""
    core, outer = colours
    bm = bmesh.new()
    r = length * 0.2  # half width of the star
    reach = length * 0.55  # how far the flash spikes forward
    faces = []
    for ang in (0.0, math.pi / 2, math.pi / 4, -math.pi / 4):
        side = Vector((math.cos(ang), 0, math.sin(ang)))
        pts = [
            Vector((0, -0.02 * length, 0)),
            side * r * 0.45 + Vector((0, reach * 0.18, 0)),
            side * r + Vector((0, reach * 0.35, 0)),
            side * r * 0.35 + Vector((0, reach * 0.55, 0)),
            Vector((0, reach, 0)),
            -side * r * 0.35 + Vector((0, reach * 0.55, 0)),
            -side * r + Vector((0, reach * 0.35, 0)),
            -side * r * 0.45 + Vector((0, reach * 0.18, 0)),
        ]
        vs = [bm.verts.new(p) for p in pts]
        faces.append(("outer", bm.faces.new(vs)))
    # A bright inner burst: an octahedron stretched forward.
    c = Vector((0, reach * 0.16, 0))
    k = r * 0.55
    ring = [bm.verts.new(c + Vector((k * math.cos(a), 0, k * math.sin(a)))) for a in (0, math.pi / 2, math.pi, 1.5 * math.pi)]
    front = bm.verts.new(c + Vector((0, reach * 0.42, 0)))
    back = bm.verts.new(c + Vector((0, -reach * 0.1, 0)))
    for i in range(4):
        a, b = ring[i], ring[(i + 1) % 4]
        faces.append(("core", bm.faces.new((a, b, front))))
        faces.append(("core", bm.faces.new((b, a, back))))
    bm.faces.index_update()
    kinds = {f.index: kind for kind, f in faces}
    me = bpy.data.meshes.new("Flash")
    bm.to_mesh(me)
    bm.free()
    flash = bpy.data.objects.new("Flash", me)
    bpy.context.scene.collection.objects.link(flash)
    me.materials.append(material)
    paint(flash, palette, lambda p: core if kinds[p.index] == "core" else outer)
    flash.location = tip
    return flash


def _key(obj, path, frames_values, interpolation="BEZIER"):
    """Keys obj.<path> (a vector property) at {frame: value tuple}."""
    for f, value in frames_values:
        setattr(obj, path, value)
        obj.keyframe_insert(path, frame=f)
    ad = obj.animation_data
    for fc in _fcurves(ad.action, ad.action_slot):
        if fc.data_path == path:
            for kp in fc.keyframe_points:
                kp.interpolation = interpolation


def _fcurves(action, slot=None):
    """F-curves of an action (Blender 4.4+ slotted layers, or the legacy list)."""
    if hasattr(action, "layers") and action.layers:
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    if slot is None or bag.slot == slot:
                        yield from bag.fcurves
    elif hasattr(action, "fcurves"):
        yield from action.fcurves


def _use(action, obj):
    """Points obj at action, on a slot of its own."""
    if obj.animation_data is None:
        obj.animation_data_create()
    ad = obj.animation_data
    ad.action = action
    if hasattr(ad, "action_slot"):
        slot = next((s for s in action.slots if s.name_display == obj.name), None)
        if slot is None:
            slot = action.slots.new(id_type="OBJECT", name=obj.name)
        ad.action_slot = slot


def _ease(t):
    return t * t * (3 - 2 * t)


def build_gun(name, src_dir, out_dir):
    cfg = GUNS[name]
    _clear()
    path = os.path.join(src_dir, cfg["src"] + ".glb")
    bpy.ops.import_scene.gltf(filepath=path)
    scene = bpy.context.scene
    meshes = [o for o in scene.objects if o.type == "MESH"]
    for o in meshes:  # bake each part's import transform into its mesh
        w = o.matrix_world.copy()
        o.parent = None
        o.data.transform(w)
        o.matrix_world = Matrix.Identity(4)
    for o in [o for o in scene.objects if o.type != "MESH"]:
        bpy.data.objects.remove(o)

    pts = [v.co.copy() for o in meshes for v in o.data.vertices]
    G = _frame(cfg["muzzle"], cfg["up"], cfg["grip"], pts, cfg["length"], cfg.get("chunk", 1.0))

    # Face colours, read before the materials go: material colour, or the vertex colours.
    palette = Palette()
    face_rgb = {}
    for o in meshes:
        me = o.data
        vc = me.color_attributes.get("Color") if me.color_attributes else None
        for p in me.polygons:
            mat = me.materials[p.material_index] if me.materials else None
            mname = mat.name.split(".")[0] if mat else ""
            if cfg["colours"] is not None:
                rgb = cfg["colours"].get(mname)
                if rgb is None:
                    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
                    rgb = tuple(srgb(c) for c in bsdf.inputs[0].default_value[:3])
            elif mname in cfg.get("tint", {}):
                rgb = cfg["tint"][mname]
            else:
                cs = [vc.data[li].color_srgb for li in p.loop_indices]
                rgb = tuple(int(round(sum(c[i] for c in cs) / len(cs) * 255 / 4)) * 4 for i in range(3))
            face_rgb[(o.name, p.index)] = rgb

    material = None  # made after every colour is known
    for o in meshes:
        layer_rgb = [face_rgb[(o.name, p.index)] for p in o.data.polygons]
        o["_rgb"] = [c for rgb in layer_rgb for c in rgb]
        o.data.transform(G)

    body = next(o for o in meshes if o.name != "Magazine")
    body.name = "Body"
    # Pick out the moving part.
    kind, _, rule = cfg["part_from"].partition(":")
    if kind == "object":
        part = next(o for o in meshes if o.name == rule)
        part.name = cfg["part"]
    else:
        Ginv = G.inverted()
        if kind == "material":
            mat_name, _, cond = rule.partition(":")
            mats = [m.name.split(".")[0] for m in body.data.materials]

            def select(f):
                if mats[f.material_index] != mat_name:
                    return False
                if cond.startswith("x>"):
                    c = Ginv @ f.calc_center_median()
                    return c.x > float(cond[2:])
                return True
        else:  # islands:x<lo>:<hi> in the imported frame
            lo, hi = (float(v) for v in rule[1:].split(":"))
            bm = bmesh.new()
            bm.from_mesh(body.data)
            bm.faces.ensure_lookup_table()
            chosen = set()
            for isl in _islands(bm):
                xs = [(Ginv @ v.co).x for f in isl for v in f.verts]
                if min(xs) >= lo and max(xs) <= hi:
                    chosen.update(f.index for f in isl)
            bm.free()

            def select(f):
                return f.index in chosen
        rgb = list(body["_rgb"])
        sel_idx = []
        bm = bmesh.new()
        bm.from_mesh(body.data)
        bm.faces.ensure_lookup_table()
        sel_idx = [select(f) for f in bm.faces]
        bm.free()
        part = _separate(body, select, cfg["part"])
        part["_rgb"] = [c for i, s in enumerate(sel_idx) if s for c in rgb[i * 3:i * 3 + 3]]
        body["_rgb"] = [c for i, s in enumerate(sel_idx) if not s for c in rgb[i * 3:i * 3 + 3]]

    for o in (body, part):
        rgb = list(o["_rgb"])
        for i in range(0, len(rgb), 3):
            palette.uv(tuple(rgb[i:i + 3]))
    for c in cfg["flash"]:
        palette.uv(c)
    material = palette.material(name)
    for o in (body, part):
        rgb = list(o["_rgb"])
        o.data.materials.clear()
        o.data.materials.append(material)
        for p in o.data.polygons:
            p.material_index = 0
        paint(o, palette, lambda p, rgb=rgb: tuple(rgb[p.index * 3:p.index * 3 + 3]))
        del o["_rgb"]
        for p in o.data.polygons:
            p.use_smooth = False

    # Pivots: the drum turns about its own axis; the others move from their centre.
    co = [v.co for v in part.data.vertices]
    lo = Vector([min(c[i] for c in co) for i in range(3)])
    hi = Vector([max(c[i] for c in co) for i in range(3)])
    pivot = (lo + hi) / 2
    if cfg["part"] == "Magazine":
        pivot = Vector((pivot.x, pivot.y, hi.z))
    _recentre(part, pivot)

    # The muzzle: the middle of the vertices at the far +Y end.
    allv = [v.co for v in body.data.vertices] + [part.matrix_world @ v.co for v in part.data.vertices]
    ymax = max(c.y for c in allv)
    tipv = [c for c in allv if c.y > ymax - 0.015 * cfg["length"]]
    tip = Vector((sum(c.x for c in tipv) / len(tipv), ymax, sum(c.z for c in tipv) / len(tipv)))
    flash = build_flash_mesh(tip, cfg["length"], cfg["flash"], palette, material)

    root = bpy.data.objects.new(name, None)
    scene.collection.objects.link(root)
    root.empty_display_size = cfg["length"] * 0.2
    body.parent = root
    bpy.context.view_layer.update()
    for o in (part, flash):
        w = o.matrix_world.copy()
        o.parent = body
        o.matrix_parent_inverse = Matrix.Identity(4)
        o.matrix_world = w
    root["muzzle"] = list(tip)
    root["grip"] = [0.0, 0.0, 0.0]

    for o in (body, part, flash):
        o.rotation_mode = "XYZ"
    rest = {o.name: (o.location.copy(), o.rotation_euler.copy(), o.scale.copy()) for o in (body, part, flash)}
    L = cfg["length"]

    def rest_keys(o, f0, f1):
        loc, rot, scl = rest[o.name]
        _key(o, "location", [(f0, loc), (f1, loc)])
        _key(o, "rotation_euler", [(f0, rot), (f1, rot)])

    def recoil(action, kick=1.0, start=1):
        _use(action, body)
        loc, rot, _ = rest[body.name]
        back = Vector((0, -0.07 * L * kick, 0.012 * L * kick))
        _key(body, "location", [(start, loc), (start + 2, loc + back), (start + 3, loc + back * 0.9),
                                (start + 6, loc + back * 0.2), (start + 9, loc)])
        up = rot.copy()
        up.x += math.radians(9 * kick)
        half = rot.copy()
        half.x += math.radians(2 * kick)
        _key(body, "rotation_euler", [(start, rot), (start + 2, up), (start + 3, up.copy()), (start + 6, half), (start + 9, rot)])

    def flash_keys(action, on, off):
        _use(action, flash)
        z = Vector((0.0, 0.0, 0.0))
        _key(flash, "scale", [(1, z), (on, Vector((1, 1, 1))), (on + 1, Vector((1.25, 0.8, 1.25))),
                              (on + 2, Vector((0.9, 1.1, 0.9))), (off, z), (10, z)], "CONSTANT")

    zero = Vector((0, 0, 0))
    flash.scale = zero

    recoil_a = bpy.data.actions.new("Recoil")
    recoil(recoil_a)

    fire = bpy.data.actions.new("Fire")
    recoil(fire)
    flash_keys(fire, 2, 5)
    _use(fire, part)
    ploc, prot, pscl = rest[part.name]
    if cfg["part"] == "Pump":
        _key(part, "location", [(1, ploc), (5, ploc), (7, ploc + Vector((0, -0.12 * L, 0))), (9, ploc), (10, ploc)])
    elif cfg["part"] == "Drum":
        turned = prot.copy()
        turned.y += math.radians(60)
        _key(part, "rotation_euler", [(1, prot), (4, prot), (9, turned), (10, turned)])
    elif cfg["part"] == "Emitter":
        _key(part, "scale", [(1, pscl), (2, Vector((1.3, 1.3, 1.3))), (5, pscl), (10, pscl)])
    else:
        _key(part, "location", [(1, ploc), (10, ploc)])

    reload_name = "Charge" if cfg["part"] == "Emitter" else "Reload"
    rel = bpy.data.actions.new(reload_name)
    _use(rel, part)
    if cfg["part"] == "Magazine":
        down = ploc + Vector((0, 0.02 * L, -0.45 * L))
        tilt = prot.copy()
        tilt.x += math.radians(-14)
        _key(part, "location", [(1, ploc), (3, ploc + Vector((0, 0, -0.04 * L))), (8, down), (16, down), (21, ploc + Vector((0, 0, -0.03 * L))), (24, ploc)])
        _key(part, "rotation_euler", [(1, prot), (8, tilt), (16, tilt), (24, prot)])
        _use(rel, body)
        loc, rot, _ = rest[body.name]
        tip_up = rot.copy()
        tip_up.y += math.radians(-12)  # roll the gun to show the well
        _key(body, "rotation_euler", [(1, rot), (6, tip_up), (20, tip_up), (24, rot)])
    elif cfg["part"] == "Pump":
        back = ploc + Vector((0, -0.12 * L, 0))
        _key(part, "location", [(1, ploc), (5, back), (9, ploc), (14, ploc), (18, back), (22, ploc), (24, ploc)])
    elif cfg["part"] == "Drum":
        spun = prot.copy()
        spun.y += math.radians(360)
        _key(part, "rotation_euler", [(1, prot), (20, spun), (24, spun)])
    else:
        big = Vector((1.35, 1.35, 1.35))
        _key(part, "scale", [(1, pscl), (4, big), (8, pscl), (12, big), (16, pscl), (20, big), (24, pscl)])

    # Each action goes on an NLA track of the same name on every part it keys, so the glTF
    # export (NLA_TRACKS mode) merges them into one animation per action.
    for o in (body, part, flash):
        o.location, o.rotation_euler, o.scale = rest[o.name]
        if o.animation_data is None:
            o.animation_data_create()
        ad = o.animation_data
        ad.action = None
        for action in bpy.data.actions:
            slot = next((s for s in action.slots if s.name_display == o.name), None)
            if slot is None:
                continue
            track = ad.nla_tracks.new()
            track.name = action.name
            strip = track.strips.new(action.name, int(action.frame_range[0]), action)
            if hasattr(strip, "action_slot"):
                strip.action_slot = slot
            track.mute = True  # no track plays by default: the gun rests with the flash hidden
    flash.scale = zero
    for a in bpy.data.actions:
        a.use_fake_user = True
    scene.frame_start, scene.frame_end = 1, 24

    os.makedirs(out_dir, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0  # no .blend1 backups
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(out_dir, f"{name}.blend")))
    bpy.ops.object.select_all(action="DESELECT")
    for o in (root, body, part, flash):
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(os.path.join(out_dir, f"{name}.glb")),
        export_format="GLB",
        use_selection=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
    )
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in (body, part, flash))
    print(f"GUN {name}: {tris} tris, {len(palette.colours)} colours, muzzle {tuple(round(c, 3) for c in tip)}, "
          f"actions {sorted(a.name for a in bpy.data.actions)}")


def main(argv):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--src", required=True, help="folder holding the poly.pizza <id>.glb files")
    p.add_argument("--out", default="art/models")
    p.add_argument("--gun", action="append", choices=sorted(GUNS), help="build only these (default all)")
    args = p.parse_args(argv)
    for name in args.gun or sorted(GUNS):
        build_gun(name, args.src, args.out)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
