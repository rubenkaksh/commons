"""Build the four roster heroes (docs/specs/2026-10-05-hero-roster-design.md) as rigged models.

  bulwark  TANK       Quaternius "Mech" (red panda pilot), CC0      poly.pizza D5wW2jDO42
  blitz    GRENADIER  Quaternius "Hazmat" (Toon Shooter), CC0       poly.pizza z3TSQYx1Kn
  medic    HEALER     Quaternius "Animated Robot", CC0              Robot.blend
  striker  RIFLEMAN   Thola "Sci-fi lowpoly character", CC BY 4.0   Character.blend

Each becomes art/models/<hero>.blend and <hero>.glb: one armature facing -Y, feet on z=0, one
palette material, a `handslot.r` gun bone (tail = grip, +Y = barrel, +Z = up in the aim pose, so
the build_guns.py guns hold with --gun-rot 0,0,0) and the nine clips the oblique sprite renderer
uses, named like vex.glb: Idle, Run, Fire, Dash, Q, F, Ult, Hit, Death. Casts (Q, F, Ult) put the
wind-up in the first half and the release in the second (G18). Clips come from the source where
it has a fitting one and are keyframed on top of sampled source poses where it does not; see
SOURCE_CLIPS in each builder.

  blender -b --python tools/art/build_new_heroes.py -- --hero bulwark --source path/D5wW2jDO42.glb --out art/models

Sprites: tools/art/render_new_heroes.py renders all four with their gun, gun bone, figure size and
frame size (HEROES there is the one source for those numbers).
"""

import argparse
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hero_kit as hk  # noqa: E402

X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
FWD = Vector((0, -1, 0))
RIGHT = Vector((-1, 0, 0))  # the hero's right-hand side when facing -Y

CLIPS = ("Idle", "Run", "Fire", "Dash", "Q", "F", "Ult", "Hit", "Death")


def _meshes():
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def _drop(names):
    for n in names:
        o = bpy.data.objects.get(n)
        if o is not None:
            bpy.data.objects.remove(o)


def _drop_empties():
    for o in list(bpy.context.scene.objects):
        if o.type == "EMPTY":
            for c in o.children:
                w = c.matrix_world.copy()
                c.parent = None
                c.matrix_world = w
            bpy.data.objects.remove(o)


def _lowest(rig, samples, bone):
    """Index of the sample where [bone]'s head is lowest (deepest crouch)."""
    p = hk.Poser(rig)
    best, idx = math.inf, 0
    for i, s in enumerate(samples):
        z = p.load(s).matrix(bone).translation.z
        if z < best:
            best, idx = z, i
    return idx


# ------------------------------------------------------------------------------- bulwark


class Bulwark:
    """The mech: biggest hero (~1.25x a KayKit hero), shotgun on a chest mount (it has no arms)."""

    hero = "bulwark"
    height = 2.8
    forward = (0, -1, 0)
    centre = "bounds"  # the source rig origin sits behind the cabin
    # clip -> (source action, first frame, last frame)
    SOURCE_CLIPS = {
        "Idle": ("Idle", 0, 80),
        "Run": ("Run", 0, 20),
        "Fire": ("Shoot_Big", 0, 9),
        "Hit": ("HitRecieve_2", 2, 9),
        "Death": ("Death", 0, 13),
        "_land": ("Jump_Landing", 0, 20),
    }
    MAIN = (226, 108, 30)
    TRIM = (54, 58, 66)
    STEEL = (128, 134, 142)

    def prepare(self, rig):
        pass

    def keep(self, obj):
        return True

    def colour(self, obj, poly, rgb, mat):
        r, g, b = rgb
        if abs(r - 192) < 20 and abs(g - 88) < 20 and b < 60:
            k = (r + g + b) / (192 + 88 + 32)
            return tuple(min(255, c * k) for c in self.MAIN)
        if r == g == b and r < 90:
            return self.TRIM
        if r == g == b and 90 <= r < 160:
            return self.STEEL
        return rgb

    FEET = (("Foot.L", "LowerLeg.L"), ("Foot.R", "LowerLeg.R"))

    def _feet_ride(self, edit):
        """Wraps an authored edit so the unparented foot bones (the source's IK targets, now
        baked) stay rigidly on their shins instead of being left behind when the body moves."""

        def op(p, t):
            before = {f: (p.matrix(f), p.matrix(shin)) for f, shin in self.FEET}
            edit(p, t)
            for f, shin in self.FEET:
                foot, shin0 = before[f]
                p._set(f, p.matrix(shin) @ shin0.inverted() @ foot)

        return op

    def clips(self, rig, baked):
        c = {k: baked[k] for k in ("Idle", "Fire", "Hit", "Death")}
        idle0 = baked["Idle"][0]
        land = baked["_land"]
        crouch = land[_lowest(rig, land, "Body")]
        author = lambda n, base, edit: hk.author(rig, n, base, self._feet_ride(edit))

        def brace(p, t):
            # Wind-up: rear up and back; release: slam down into the landing crouch, leaning
            # into the shield-front, and hold it braced to the end.
            rear = hk.bump(t, 0.0, 0.45, 0.58)
            slam = hk.smooth(t, 0.5, 0.6)
            p.move("Body", (0, 0.06 * rear - 0.1 * slam, 0.22 * rear - 0.12 * slam))
            p.rot("Body", X, -14 * rear + 14 * slam)
            p.rot("Chest", X, -8 * rear + 10 * slam)
            p.rot("Head", X, 6 * rear - 10 * slam)

        c["F"] = author(25, lambda t: hk.blend(idle0, crouch, hk.smooth(t, 0.5, 0.6)), brace)

        # The source run strides so wide that the trailing leg reaches head height in the oblique
        # view; damp the leg swing toward the idle stance (the body bob stays).
        legs = ("UpperLeg.L", "LowerLeg.L", "UpperLeg.R", "LowerLeg.R", "Foot.L", "Foot.R")
        c["Run"] = run = [hk.blend(s, idle0, 0.55, legs) for s in baked["Run"]]

        def dash(p, t):
            p.move("Body", (0, -0.08, -0.04))
            p.rot("Body", X, 12)
            p.rot("Chest", X, 6)

        c["Dash"] = author(13, lambda t: hk.sample_at(run, (t * 1.5) % 1.0, loop=True), dash)

        def charge_base(t):
            sink = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.5, 0.6))
            go = hk.smooth(t, 0.5, 0.58) * (1 - 0.6 * hk.smooth(t, 0.85, 1.0))
            base = hk.blend(idle0, crouch, 0.8 * sink)
            return hk.blend(base, hk.sample_at(run, (t * 2.0) % 1.0, loop=True), go)

        def charge(p, t):
            # Q, dash attack. Wind-up: sink into the landing crouch and rock back; release: drive
            # forward in a fast low stride, shoulder-first, and settle.
            sink = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.5, 0.6))
            go = hk.smooth(t, 0.5, 0.58) * (1 - 0.6 * hk.smooth(t, 0.85, 1.0))
            p.rot("Body", X, -8 * sink + 14 * go)
            p.rot("Chest", X, 6 * go)
            p.rot("Chest", Z, 10 * sink - 12 * go)
            p.move("Body", (0, 0.06 * sink - 0.1 * go, -0.04 * go))

        c["Q"] = author(21, charge_base, charge)

        def hook(p, t):
            # Ult, hook. Wind-up: rear back, the gun shoulder twisted back; release: snap the
            # shoulder through, then yank back into a braced crouch (pulling the enemies in).
            wind = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.5, 0.58))
            snap = hk.bump(t, 0.5, 0.58, 0.72)
            yank = hk.smooth(t, 0.66, 0.82) * (1 - 0.5 * hk.smooth(t, 0.92, 1.0))
            p.move("Body", (0, 0.06 * wind - 0.08 * snap + 0.1 * yank, 0.12 * wind))
            p.rot("Body", X, -12 * wind + 16 * snap - 10 * yank)
            p.rot("Chest", Z, -24 * wind + 18 * snap)
            p.rot("Chest", X, -10 * wind + 8 * snap - 6 * yank)
            p.rot("Head", X, 6 * wind - 6 * snap)

        def hook_base(t):
            yank = hk.smooth(t, 0.66, 0.82) * (1 - 0.5 * hk.smooth(t, 0.92, 1.0))
            return hk.blend(idle0, crouch, 0.6 * yank)

        c["Ult"] = author(25, hook_base, hook)
        return c

    def aim_sample(self, clips):
        return clips["Idle"][0]

    def slot(self, rig, meshes, clips, extras):
        # No arms: the shotgun rides on the right shoulder plate like a turret, above the hip
        # actuator, so the oblique camera sees it over the body instead of below it.
        lo, hi = hk.pose_bounds(rig, meshes, clips["Idle"][0])
        grip = Vector((lo.x + 0.42, (lo.y + hi.y) / 2 + 0.1, hi.z - 0.12))
        return "Chest", grip, FWD


def _posed_points(rig, obj, sample):
    """World vertex positions of a skinned [obj] with the rig in [sample]."""
    hk.Poser(rig).load(sample)
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(deps)
    me = ev.to_mesh()
    pts = [ev.matrix_world @ v.co for v in me.vertices]
    ev.to_mesh_clear()
    return pts


def _barrel(pts, towards):
    """(centre, unit long axis) of a point cloud, the axis signed to agree with [towards]."""
    a = np.array([tuple(p) for p in pts])
    c = a.mean(0)
    _, _, vt = np.linalg.svd(a - c, full_matrices=False)
    axis = Vector(vt[0]).normalized()
    if axis.dot(Vector(towards)) < 0:
        axis = -axis
    return Vector(c), axis


ARM_KEYS = ("Shoulder", "Arm", "Pinky", "Ring", "Middle", "Index", "Thumb", "Palm", "Hand")


def _arm_bones(rig, side=None):
    names = [b.name for b in rig.pose.bones if any(k in b.name for k in ARM_KEYS)]
    if side:
        names = [n for n in names if n.endswith(side)]
    return names


def _reach(p, upper, lower, hand, target, pole):
    """Two-bone IK by hand: bends [upper]/[lower] so the head of [hand] lands on [target], the
    elbow swinging toward [pole] (a direction)."""
    s = p.matrix(upper).translation
    e0 = p.matrix(lower).translation
    a = (e0 - s).length
    b = (p.matrix(hand).translation - e0).length
    t = Vector(target)
    d = min((t - s).length, (a + b) * 0.999)
    u = (t - s).normalized()
    cos_a = max(-1.0, min(1.0, (a * a + d * d - b * b) / (2 * a * d)))
    v = Vector(pole) - u * Vector(pole).dot(u)
    v.normalize()
    elbow = s + a * (cos_a * u + math.sqrt(1 - cos_a * cos_a) * v)
    p.aim(upper, elbow - s)
    e = p.matrix(lower).translation
    # aim the forearm so the hand (not the bone's own +Y) points at the target
    hd = p.matrix(hand).translation - e
    m = p.matrix(lower)
    q = hd.normalized().rotation_difference((t - e).normalized())
    p._set(lower, Matrix.Translation(e) @ q.to_matrix().to_4x4() @ Matrix.Translation(-e) @ m)
    return p


# ------------------------------------------------------------------------------- blitz


class Blitz:
    """The grenadier: Hazmat suit, grenade launcher held where the source holds its own."""

    hero = "blitz"
    height = 2.25
    forward = (0, -1, 0)
    SOURCE_CLIPS = {
        "_idle": ("Idle", 0, 40),
        "_aim": ("Idle_Shoot", 0, 0),
        "Run": ("Run_Gun", 0, 17),
        "Hit": ("HitReact", 0, 10),
        "Death": ("Death", 0, 18),
        "_duck": ("Duck", 0, 40),
    }

    def prepare(self, rig):
        pass

    def keep(self, obj):
        return obj.name.startswith("Character_")

    DEATH_KNEE = 35  # degrees the left thigh lifts as the knee folds in the death collapse
    SUIT = (244, 190, 34)  # hazard yellow: brighter than the source's mustard, clear of Bulwark's orange

    def colour(self, obj, poly, rgb, mat):
        r, g, b = rgb
        if r > 100 and g > 60 and b < 0.5 * r:
            return self.SUIT
        return rgb

    # Hip carry (hero space, after normalise): the source holds the launcher at arm's length,
    # which in a 192 px oblique frame pokes the muzzle off the sprite. Grip at the right hip,
    # elbow bent back; the left hand supports the barrel.
    GRIP = (-0.22, -0.42, 0.98)
    SUPPORT = (-0.14, -0.70, 1.02)

    def carry(self, rig, base):
        p = hk.Poser(rig).load(base)
        _reach(p, "UpperArm.R", "LowerArm.R", "Index1.R", self.GRIP, (-0.35, 0.6, -0.6))
        _reach(p, "UpperArm.L", "LowerArm.L", "Index1.L", self.SUPPORT, (0.7, 0.1, -0.7))
        return p.capture()

    def clips(self, rig, baked):
        c = {"Hit": baked["Hit"]}
        arms = _arm_bones(rig)
        hold = self.carry(rig, baked["_aim"][0])
        # Death: the source fall flings both arms out into a stiff, straight-legged T. Keep its
        # fall, but loosen it into a collapse: the arms settle limp beside the body (the
        # breathing idle's hang, relative to the torso, so the launcher drops with the right
        # hand), one knee folds up, and the helmet lolls to the side.
        death = baked["Death"]
        relaxed = baked["_idle"][0]
        n = len(death)

        def collapse(p, t):
            fold = hk.smooth(t, 0.25, 0.8)
            torso = p.matrix("Torso")
            down, out = -torso.col[1].xyz.normalized(), torso.col[0].xyz.normalized()
            for side, sx in ((".L", 1), (".R", -1)):
                p.aim("UpperArm" + side, down + out * (0.45 * sx), fold)
                p.aim("LowerArm" + side, down + out * (0.15 * sx), fold)
            ride = {f: (p.matrix(f), p.matrix(s)) for f, s in (("Foot.L", "LowerLeg.L"),)}
            hinge = p.matrix("UpperLeg.L").col[0].xyz
            p.rot("UpperLeg.L", hinge, self.DEATH_KNEE * fold)
            p.rot("LowerLeg.L", p.matrix("LowerLeg.L").col[0].xyz, -2 * self.DEATH_KNEE * fold)
            for f, (foot, shin0) in ride.items():
                p._set(f, p.matrix("LowerLeg.L") @ shin0.inverted() @ foot)
            p.rot("Head", p.matrix("Head").col[1].xyz, 28 * fold)

        def death_base(t):
            s = hk.sample_at(death, t)
            return hk.blend(s, relaxed, hk.smooth(t, 0.0, 0.3), arms)

        c["Death"] = hk.author(rig, n, death_base, collapse)
        # Idle: the source's breathing idle with the arms in the hip carry.
        c["Idle"] = [hk.blend(s, hold, 1.0, arms) for s in baked["_idle"]]
        idle0 = c["Idle"][0]
        # Run: the source's gun run (legs, torso bob), arms locked to the carry.
        c["Run"] = [hk.blend(s, hold, 1.0, arms) for s in baked["Run"]]

        def fire(p, t):
            # The launcher's kick peaks at gun frames 3-4 (t ~ 0.25-0.33): the arms ride it up.
            p.load(idle0)
            k = hk.bump(t, 0.1, 0.3, 0.75)
            p.rot("Torso", X, -7 * k)
            p.move("Body", (0, 0.05 * k, 0))
            p.rot("UpperArm.R", X, -16 * k)
            p.rot("UpperArm.L", X, -12 * k)

        c["Fire"] = hk.author(rig, 9, lambda t: idle0, fire)

        duck = baked["_duck"]
        low = duck[_lowest(rig, duck, "Hips")]

        crouch = hk.blend(low, hold, 1.0, _arm_bones(rig, ".R"))  # crouched, launcher still held

        def swing(p, keys, t):
            # Left arm along a path of (t, upper-arm dir, forearm dir) keys, straight-line blended.
            for (t0, u0, f0), (t1, u1, f1) in zip(keys, keys[1:]):
                if t <= t1:
                    w = hk.smooth(t, t0, t1)
                    break
            else:
                (t0, u0, f0), (t1, u1, f1), w = keys[-2], keys[-1], 1.0
            lerp = lambda a, b: Vector(a).lerp(Vector(b), w).normalized()
            p.aim("UpperArm.L", lerp(u0, u1))
            p.aim("LowerArm.L", lerp(f0, f1))

        def frag(p, t):
            # Q, frag grenade. Wind-up: turn the left shoulder back and cock the grenade behind
            # the helmet; release: whip it overhand and follow through low.
            p.load(idle0)
            cock = hk.smooth(t, 0.0, 0.42)
            throw = hk.smooth(t, 0.5, 0.64)
            p.rot("Torso", Z, 22 * cock - 38 * throw)
            p.rot("Torso", X, -6 * cock + 16 * throw)
            swing(p, [
                (0.0, (0.6, -0.35, -0.72), (-0.69, -0.7, -0.18)),
                (0.42, (0.55, 0.55, 0.62), (0.25, 0.1, 0.96)),
                (0.5, (0.55, 0.55, 0.62), (0.25, 0.1, 0.96)),
                (0.64, (0.2, -0.75, 0.62), (0.1, -0.85, 0.5)),
                (1.0, (0.25, -0.55, -0.8), (0.15, -0.6, -0.78)),
            ], t)

        c["Q"] = hk.author(rig, 21, lambda t: idle0, frag)

        def molotov(p, t):
            # F, Molotov. Wind-up: crouch with the bottle swung back low; release: rise and lob it
            # underhand in a high arc.
            down = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.5, 0.7))
            p.load(hk.blend(idle0, crouch, 0.7 * down))
            lob = hk.smooth(t, 0.5, 0.68)
            p.rot("Torso", Z, 16 * down - 14 * lob)
            p.rot("Torso", X, 10 * down - 8 * lob)
            swing(p, [
                (0.0, (0.6, -0.35, -0.72), (-0.69, -0.7, -0.18)),
                (0.42, (0.3, 0.6, -0.74), (0.3, 0.75, -0.6)),
                (0.5, (0.3, 0.6, -0.74), (0.3, 0.75, -0.6)),
                (0.68, (0.2, -0.55, 0.81), (0.15, -0.45, 0.88)),
                (1.0, (0.3, -0.45, 0.84), (0.2, -0.35, 0.92)),
            ], t)

        c["F"] = hk.author(rig, 21, lambda t: idle0, molotov)

        def barrage(p, t):
            # Wind-up: lean back and point the launcher at the sky; release: three heavy kicks.
            up = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.9, 1.0))
            p.load(idle0)
            kicks = sum(hk.bump(t, a, a + 0.05, a + 0.13) for a in (0.5, 0.64, 0.78))
            p.rot("Abdomen", X, -14 * up - 5 * kicks)
            p.rot("Torso", X, -12 * up)
            for arm in ("UpperArm.R", "UpperArm.L"):
                p.rot(arm, X, -38 * up - 12 * kicks)
            p.move("Body", (0, 0.04 * kicks, -0.05 * up))

        c["Ult"] = hk.author(rig, 25, lambda t: idle0, barrage)

        run = c["Run"]

        def dash(p, t):
            p.load(hk.sample_at(run, (t * 1.6) % 1.0, loop=True))
            p.rot("Body", X, 20)
            p.rot("Head", X, -12)
            p.move("Body", (0, -0.05, -0.06))

        c["Dash"] = hk.author(rig, 13, lambda t: idle0, dash)
        return c

    def aim_sample(self, clips):
        return clips["Idle"][0]

    def slot(self, rig, meshes, clips, extras):
        # Grip in the right hand of the carry, barrel level and straight ahead.
        hand = hk.Poser(rig).load(self.aim_sample(clips)).matrix("Index1.R").translation
        return "LowerArm.R", hand, FWD


# ------------------------------------------------------------------------------- medic


class Medic:
    """The healer: Quaternius' TV-headed robot, white with teal, ray gun held at the hip."""

    hero = "medic"
    height = 2.25
    forward = (0, -1, 0)
    SOURCE_CLIPS = {
        "_idle": ("Robot_Idle", 0, 80),
        "Run": ("Robot_Running", 0, 23),
    }
    WHITE = (234, 238, 240)
    TEAL = (24, 172, 164)
    VISOR = (22, 30, 38)
    # Pistol hold (hero space after normalise): grip ahead of the right hip, elbow bent back.
    GRIP = (-0.30, -0.50, 0.86)
    DASH_DAMP = 0.5  # how far the dash's run stride and bob are pulled toward the idle stance
    DASH_DUCK = 0.18  # how far (of the hip height) the body ducks in the dash
    DEATH_TIP = 80  # degrees the powered-down body falls back
    DEATH_DROP = 0.7  # how far (of the hip height) the knees buckle before the fall
    DEATH_SLIDE = 0.5  # metres the body slides forward so the lying figure stays in frame

    def prepare(self, rig):
        pass

    def keep(self, obj):
        return True

    def colour(self, obj, poly, rgb, mat):
        r, g, b = rgb
        if r > g + 30 and r > b + 80:  # the source's orange shell
            return self.WHITE
        if max(rgb) - min(rgb) < 24 and r > 90:  # grey joints and trim
            return self.TEAL
        if max(rgb) < 40:
            return self.VISOR
        return rgb

    def hold(self, rig, base):
        p = hk.Poser(rig).load(base)
        _reach(p, "UpperArm.R", "LowerArm.R", "Middle1.R", self.GRIP, (-0.45, 0.6, -0.65))
        return p.capture()

    def clips(self, rig, baked):
        right = _arm_bones(rig, ".R")
        left = _arm_bones(rig, ".L")
        idle_src = baked["_idle"]
        c = {}
        hold = self.hold(rig, idle_src[0])
        c["Idle"] = [hk.blend(s, hold, 1.0, right) for s in idle_src]
        idle0 = c["Idle"][0]
        c["Run"] = run = [hk.blend(s, hold, 1.0, right) for s in baked["Run"]]

        def fire(p, t):
            # Continuous beam: a small pulse of recoil at the start, then a held, braced aim.
            k = hk.bump(t, 0.05, 0.25, 0.6)
            p.rot("Torso", X, -4 * k)
            p.rot("UpperArm.R", X, -8 * k)
            p.move("Body", (0, 0.03 * k, 0))

        c["Fire"] = hk.author(rig, 9, lambda t: idle0, fire)

        # Dash: a low, fast scuttle. The dome already fills the top of the frame, so the dash
        # stays inside the same frame budget as the shipped heroes: the run's stride and bob are
        # halved toward the idle stance, and the body ducks (knees bent, feet planted) instead of
        # pitching the dome forward and up out of the sprite.
        legs = (("UpperLeg.L", "LowerLeg.L", "Foot.L"), ("UpperLeg.R", "LowerLeg.R", "Foot.R"))
        stride = ["Body"] + [b for leg in legs for b in leg] + left
        hip_h = hk.Poser(rig).load(idle0).matrix("UpperLeg.L").translation.z

        def dash_base(t):
            return hk.blend(hk.sample_at(run, (t * 1.6) % 1.0, loop=True), idle0, self.DASH_DAMP, stride)

        def dash(p, t):
            _crouch(p, "Body", legs, self.DASH_DUCK * hip_h, pole=(0, -1, 0.3))
            p.rot("Body", X, 8)
            p.rot("Head", X, -4)

        c["Dash"] = hk.author(rig, 13, dash_base, dash)

        def hit(p, t):
            k = hk.bump(t, 0.0, 0.2, 1.0)
            p.rot("Torso", X, -14 * k)
            p.rot("Head", X, -12 * k)
            p.rot("Head", Z, 10 * k)
            p.move("Body", (0, 0.06 * k, -0.03 * k))
            p.rot("UpperArm.L", Y, 20 * k)

        c["Hit"] = hk.author(rig, 9, lambda t: idle0, hit)

        # The source death pops the head off and sprawls the robot (big head first) far out of the
        # sprite frame. Instead it staggers, its knees buckle so it drops onto its seat, and it
        # powers down falling back flat, knees up, the dome lolled to one side and the arms
        # dropped beside it: from the oblique camera the visor, body and legs all read (a forward
        # slump left only the dome showing). The whole body slides forward as it falls so the
        # lying figure stays near the hero's spot, inside the shipped heroes' frame budget.
        def death(p, t):
            k = hk.bump(t, 0.0, 0.12, 0.35)
            drop = hk.smooth(t, 0.15, 0.5)
            fall = hk.smooth(t, 0.4, 0.8)
            p.move("Bone", (0, -self.DEATH_SLIDE * fall, 0))
            # The torso shell is skinned to Body (the legs' parent), so the fall turns Body and
            # re-solves the legs onto the planted feet: it lies back with the knees up.
            feet = {foot: p.matrix(foot) for _, _, foot in legs}
            p.move("Body", (0, 0, -self.DEATH_DROP * hip_h * drop))
            p.rot("Body", X, -12 * k - 6 * drop - self.DEATH_TIP * fall)
            for thigh, shin, foot in legs:
                _reach(p, thigh, shin, foot, feet[foot].translation, (0, -0.4, 1))
                p._set(foot, feet[foot])
            p.rot("Body", Y, 8 * fall)
            p.rot("Head", X, -12 * k + 30 * fall)
            p.rot("Head", Y, -24 * fall)
            for side, sx in ((".L", 1), (".R", -1)):
                p.aim("UpperArm" + side, Vector((0.6 * sx, 0.75, -0.25)), fall)
                p.aim("LowerArm" + side, Vector((0.35 * sx, 0.9, -0.2)), fall)

        c["Death"] = hk.author(rig, 24, lambda t: idle0, death)

        def mend(p, t):
            # Q, mend pulse. Wind-up: draw the free hand up to the chest; release: slam the palm
            # down beside the body, dipping into it (the pulse rings out from the ground).
            up = hk.smooth(t, 0.0, 0.42)
            slam = hk.smooth(t, 0.5, 0.62) * (1 - 0.6 * hk.smooth(t, 0.85, 1.0))
            p.move("Body", (0, 0, 0.03 * up * (1 - slam) - 0.14 * slam))
            p.rot("Torso", X, -6 * up * (1 - slam) + 18 * slam)
            if slam > 0:
                p.aim("UpperArm.L", Vector((0.45, -0.25, -0.86)), slam)
                p.aim("LowerArm.L", Vector((0.3, -0.35, -0.89)), slam)
            if up * (1 - slam) > 0:
                w = up * (1 - slam)
                p.aim("UpperArm.L", Vector((0.55, -0.45, 0.2)), w)
                p.aim("LowerArm.L", Vector((-0.75, -0.4, 0.5)), w)

        c["Q"] = hk.author(rig, 21, lambda t: idle0, mend)

        def freeze(p, t):
            # F, freeze. Wind-up: turn away and pull the free hand back to the shoulder; release:
            # drive the open palm straight at the target and hold it there.
            pull = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.5, 0.6))
            push = hk.smooth(t, 0.5, 0.6) * (1 - 0.5 * hk.smooth(t, 0.88, 1.0))
            p.rot("Torso", Z, 22 * pull - 26 * push)
            p.rot("Torso", X, -4 * pull + 8 * push)
            if pull > 0:
                p.aim("UpperArm.L", Vector((0.6, 0.55, -0.55)), pull)
                p.aim("LowerArm.L", Vector((-0.2, -0.45, 0.87)), pull)
            if push > 0:
                p.aim("UpperArm.L", Vector((-0.05, -0.95, 0.2)), push)
                p.aim("LowerArm.L", Vector((-0.1, -0.97, 0.2)), push)

        c["F"] = hk.author(rig, 21, lambda t: idle0, freeze)

        def revive(p, t):
            # Ult, revive wave. Wind-up: crouch and fold both arms in; release: rise, throw both
            # arms up and out, head back, and hold the wave.
            fold = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.5, 0.62))
            rise = hk.smooth(t, 0.5, 0.66) * (1 - 0.35 * hk.smooth(t, 0.88, 1.0))
            p.move("Body", (0, 0, -0.12 * fold + 0.06 * rise))
            p.rot("Torso", X, 14 * fold - 12 * rise)
            p.rot("Head", X, 8 * fold - 14 * rise)
            for side, sx in ((".L", 1), (".R", -1)):
                if fold > 0:
                    p.aim("UpperArm" + side, Vector((0.25 * sx, -0.45, -0.86)), fold)
                    p.aim("LowerArm" + side, Vector((-0.6 * sx, -0.6, 0.2)), fold)
                if rise > 0:
                    p.aim("UpperArm" + side, Vector((0.75 * sx, -0.15, 0.65)), rise)
                    p.aim("LowerArm" + side, Vector((0.55 * sx, -0.2, 0.8)), rise)

        c["Ult"] = hk.author(rig, 25, lambda t: idle0, revive)
        return c

    def aim_sample(self, clips):
        return clips["Idle"][0]

    def slot(self, rig, meshes, clips, extras):
        hand = hk.Poser(rig).load(self.aim_sample(clips)).matrix("Middle1.R").translation
        return "Palm2.R", hand, FWD


# ------------------------------------------------------------------------------- striker


def _reparent(rig, bone, parent, clips):
    """Re-parents [bone] in the rest pose and rewrites it in every sample of [clips] (a dict of
    sample lists, edited in place) so its armature-space pose is unchanged."""
    p = hk.Poser(rig)
    worlds = {k: [p.load(s).matrix(bone) for s in v] for k, v in clips.items()}
    ebs = hk._edit(rig)
    ebs[bone].use_connect = False
    ebs[bone].parent = ebs[parent]
    hk._object_mode()
    p = hk.Poser(rig)
    for k, v in clips.items():
        for i, s in enumerate(v):
            p.load(s)
            p._set(bone, worlds[k][i])
            v[i] = p.capture()


def _crouch(p, hip, legs, depth, pole=(0, -1, 0.15)):
    """Lowers [hip] by [depth], bending each (thigh, shin, foot) leg so the ankle stays planted
    and the foot keeps its orientation."""
    if depth <= 1e-6:
        return
    keep = {foot: p.matrix(foot) for _, _, foot in legs}
    p.move(hip, (0, 0, -depth))
    for thigh, shin, foot in legs:
        m = keep[foot]
        _reach(p, thigh, shin, foot, m.translation, pole)
        p._set(foot, m)


class Striker:
    """The rifleman: Thola's sci-fi trooper, chibified (big helmet, chunky limbs, short legs) and
    recoloured violet with a lime visor; the rifle rides the source's own gun bone."""

    hero = "striker"
    height = 2.25  # before reshape (shorter legs, bigger head): ends near the others' 2.25
    forward = (0, -1, 0)
    SOURCE_CLIPS = {
        "Idle": ("Idle-loop", 1, 24),
        "Run": ("JogFront-loop", 1, 24),
        "_shoot": ("Shoot", 1, 10),
    }
    # Material slots, from the source's Godot scene (CharacterModel.tscn): 0 suit main colour,
    # 1 metal, 2 glow, 3 secondary. Rebuilt as a palette distinct from Vex (red), Rook (blue),
    # Blitz (yellow), Bulwark (orange) and Medic (white/teal), and off the green of the maps.
    SLOTS = {0: (128, 74, 196), 1: (200, 184, 232), 2: (168, 246, 64), 3: (54, 48, 66)}
    LEG = 0.55
    HEAD = 2.6
    HEAD_WIDE = 1.2  # extra helmet width and depth, so the head reads as broad as Vex's hood
    LIMB = 2.3
    TORSO = 1.85
    LEGS = (("Leg1_L", "Leg2_L", "Foot1_L"), ("Leg1_R", "Leg2_R", "Foot1_R"))

    def prepare(self, rig):
        # The mesh weights 113 torso vertices to "Spine4", a bone the rig does not have, so they
        # would lag behind the chest: fold that group into Spine3.
        o = bpy.data.objects["Cube"]
        g4, g3 = o.vertex_groups.get("Spine4"), o.vertex_groups["Spine3"]
        if g4 is not None:
            for v in o.data.vertices:
                for g in v.groups:
                    if g.group == g4.index:
                        g3.add([v.index], g.weight, "ADD")
            o.vertex_groups.remove(g4)

    def keep(self, obj):
        return obj.name != "Gun"

    def colour(self, obj, poly, rgb, mat):
        slot = poly.material_index
        if slot == 1 and all(v in self._head_verts(obj) for v in poly.vertices):
            slot = 0  # the helmet shell carries the main colour, not bare metal
        return self.SLOTS.get(slot, rgb)

    def _head_verts(self, obj):
        if getattr(self, "_head", None) is None:
            names = {g.index: g.name for g in obj.vertex_groups}
            self._head = {v.index for v in obj.data.vertices if v.groups and
                          names[max(v.groups, key=lambda g: g.weight).group] == "Head"}
        return self._head

    def reshape(self, rig, meshes):
        """Chibi proportions (the roster's big-head look): helmet scaled by HEAD (and HEAD_WIDE across), torso widened and
        deepened by TORSO, arms, hands, legs and feet thickened by LIMB, legs shortened to LEG (the
        body above drops to match); feet back on z=0."""
        B = rig.data.bones
        z0 = B["Leg1_L"].head_local.z
        k = self.LEG

        def zmap(co):
            z = co.z * k if co.z < z0 else co.z - (1 - k) * z0
            return Vector((co.x, co.y, z))

        head = B["Head"].head_local.copy()
        limb = ("Arm1", "Arm2", "Hand", "Thumb", "Leg1", "Leg2", "Foot")
        arm = ("Arm1", "Arm2", "Hand", "Thumb")
        # The wider torso would swallow the shoulders: carry each arm out by as much.
        out = (self.TORSO - 1) * B["Arm1_L"].head_local.x

        def arm_shift(name):
            if name.startswith(arm):
                return Vector((out if "_L" in name else -out, 0, 0))
            return Vector()
        for o in meshes:
            names = {g.index: g.name for g in o.vertex_groups}
            for v in o.data.vertices:
                co = v.co.copy()
                if v.groups:
                    g = names[max(v.groups, key=lambda g: g.weight).group]
                    if g == "Head":
                        d = (co - head) * self.HEAD
                        co = head + Vector((d.x * self.HEAD_WIDE, d.y * self.HEAD_WIDE, d.z))
                    elif g.startswith(("Spine", "Hip")):
                        axis_y = B["Spine5"].head_local.y
                        co = Vector((co.x * self.TORSO, axis_y + (co.y - axis_y) * self.TORSO, co.z))
                    elif g.startswith(limb) and g in B:
                        h, t = B[g].head_local, B[g].tail_local
                        d = t - h
                        c = h + d * max(0.0, min(1.0, (co - h).dot(d) / d.length_squared))
                        co = c + (co - c) * self.LIMB
                    co = co + arm_shift(g)
                v.co = zmap(co)
        ebs = hk._edit(rig)
        connected = {eb.name: eb.use_connect for eb in ebs}
        ends = {eb.name: (zmap(eb.head + arm_shift(eb.name)), zmap(eb.tail + arm_shift(eb.name)))
                for eb in ebs}
        for eb in ebs:
            eb.use_connect = False
        for eb in ebs:
            eb.head, eb.tail = ends[eb.name]
        floor = min(v.co.z for o in meshes for v in o.data.vertices)
        for eb in ebs:
            eb.head.z -= floor
            eb.tail.z -= floor
        for eb in ebs:
            eb.use_connect = connected[eb.name]
        hk._object_mode()
        for o in meshes:
            for v in o.data.vertices:
                v.co.z -= floor

    def clips(self, rig, baked):
        # The source drives both hands to its gun bone (a child of the root) by IK; parent the gun
        # bone to the chest so authored torso motion carries the rifle and the hands with it.
        _reparent(rig, "Gun.Back", "Spine5", baked)
        c = {"Idle": baked["Idle"], "Run": baked["Run"]}
        idle0 = c["Idle"][0]
        run = c["Run"]
        legs = self.LEGS
        p = hk.Poser(rig).load(idle0)
        hip_h = p.matrix("Leg1_L").translation.z
        left = ("Arm1_L", "Arm2_L")

        def fire_base(t):
            return hk.sample_at(baked["_shoot"], t)

        c["Fire"] = hk.author(rig, 10, fire_base, lambda p, t: None)

        def dash(p, t):
            _crouch(p, "Hip", legs, 0.06 * hip_h)
            p.rot("Spine1", X, 16)
            p.rot("Head", X, -10)

        c["Dash"] = hk.author(rig, 13, lambda t: hk.sample_at(run, (t * 1.6) % 1.0, loop=True), dash)

        def hit(p, t):
            k = hk.bump(t, 0.0, 0.2, 1.0)
            p.rot("Spine2", X, -14 * k)
            p.rot("Spine2", Z, 8 * k)
            p.rot("Head", X, -14 * k)

        c["Hit"] = hk.author(rig, 9, lambda t: idle0, hit)

        def death(p, t):
            # Rocked back by the hit, then drops to the knees and folds forward, rifle down.
            k = hk.bump(t, 0.0, 0.12, 0.35)
            drop = hk.smooth(t, 0.2, 0.55)
            fold = hk.smooth(t, 0.45, 0.85)
            _crouch(p, "Hip", legs, 0.52 * hip_h * drop, pole=(0, -1, -0.4))
            p.rot("Spine1", X, -10 * k + 26 * fold)
            p.rot("Spine3", X, 18 * fold)
            p.rot("Spine3", Y, -10 * fold)
            p.rot("Head", X, -16 * k + 28 * fold)
            if fold > 0:
                p.aim("Arm1_L", Vector((0.3, -0.25, -0.92)), fold)
                p.aim("Arm2_L", Vector((0.1, -0.5, -0.86)), fold)

        c["Death"] = hk.author(rig, 24, lambda t: idle0, death)

        def cloak(p, t):
            # Q, cloak. Wind-up: crouch and bring the free hand up to the helmet (the cloak
            # switch); release: sweep it down and out around the body and sink into a low,
            # hunched sneak.
            up = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.5, 0.62))
            sweep = hk.bump(t, 0.5, 0.62, 0.85)
            low = hk.smooth(t, 0.55, 0.75)
            _crouch(p, "Hip", legs, hip_h * (0.08 * up + 0.16 * low))
            p.rot("Spine1", X, 6 * up + 18 * low)
            p.rot("Spine3", Z, 10 * up - 12 * sweep)
            p.rot("Head", X, -8 * up + 6 * low)
            if up > 0:
                p.aim("Arm1_L", Vector((0.7, -0.2, 0.68)), up)
                p.aim("Arm2_L", Vector((-0.55, -0.35, 0.75)), up)
            if sweep > 0:
                p.aim("Arm1_L", Vector((0.85, 0.2, -0.5)), sweep)
                p.aim("Arm2_L", Vector((0.8, 0.45, -0.4)), sweep)

        c["Q"] = hk.author(rig, 21, lambda t: idle0, cloak)

        def mine(p, t):
            # F, sticky mine. Wind-up: twist away and swing the free arm back low; release: an
            # underhand toss forward and down, dipping into it, then settle.
            back = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.5, 0.62))
            toss = hk.smooth(t, 0.5, 0.62) * (1 - 0.5 * hk.smooth(t, 0.85, 1.0))
            _crouch(p, "Hip", legs, hip_h * (0.1 * back + 0.14 * toss))
            p.rot("Spine3", Z, 24 * back - 18 * toss)
            p.rot("Spine1", X, 6 * back + 16 * toss)
            if back > 0:
                p.aim("Arm1_L", Vector((0.35, 0.65, -0.68)), back)
                p.aim("Arm2_L", Vector((0.25, 0.75, -0.6)), back)
            if toss > 0:
                p.aim("Arm1_L", Vector((0.25, -0.75, -0.6)), toss)
                p.aim("Arm2_L", Vector((0.15, -0.9, -0.4)), toss)

        c["F"] = hk.author(rig, 21, lambda t: idle0, mine)

        def bloodlust(p, t):
            # Ult, bloodlust. Wind-up: crouch deep and curl in, head down, fist to the chest;
            # release: surge up, chest out and head thrown back, the free fist punched skyward.
            curl = hk.smooth(t, 0.0, 0.42) * (1 - hk.smooth(t, 0.5, 0.62))
            roar = hk.smooth(t, 0.5, 0.64) * (1 - 0.3 * hk.smooth(t, 0.88, 1.0))
            _crouch(p, "Hip", legs, hip_h * 0.24 * curl)
            p.rot("Spine1", X, 20 * curl - 12 * roar)
            p.rot("Spine3", X, 10 * curl - 8 * roar)
            p.rot("Head", X, 16 * curl - 22 * roar)
            if curl > 0:
                p.aim("Arm1_L", Vector((0.2, -0.55, -0.8)), curl)
                p.aim("Arm2_L", Vector((-0.75, -0.55, 0.35)), curl)
            if roar > 0:
                p.aim("Arm1_L", Vector((0.7, -0.1, 0.7)), roar)
                p.aim("Arm2_L", Vector((0.3, -0.1, 0.95)), roar)

        c["Ult"] = hk.author(rig, 25, lambda t: idle0, bloodlust)
        return c

    def aim_sample(self, clips):
        return clips["Idle"][0]

    def slot(self, rig, meshes, clips, extras):
        # The rifle goes where the source's gun sat: grip at the gun bone (where the right hand's
        # IK target was), barrel along the source gun's long axis.
        sample = self.aim_sample(clips)
        grip = hk.Poser(rig).load(sample).matrix("Gun.Back").translation
        gun = next(o for o in extras if o.name == "Gun")
        _, axis = _barrel(_posed_points(rig, gun, sample), FWD)
        return "Gun.Back", grip, axis


HEROES = {"bulwark": Bulwark, "blitz": Blitz, "medic": Medic, "striker": Striker}


def build(hero, source, out_dir):
    cfg = HEROES[hero]()
    rig = hk.load_source(source)
    cfg.prepare(rig)
    baked = {}
    for clip, (src, f0, f1) in cfg.SOURCE_CLIPS.items():
        baked[clip] = hk.bake(rig, src, f0, f1)
    hk.strip_animation(rig)
    every = _meshes()
    for o in every:
        hk.apply_mesh_modifiers(o)
    # Meshes that are not the hero (built-in weapons) go through normalise too, so a builder can
    # measure them in hero space (e.g. the grip of the gun the source animations hold), and are
    # deleted before export.
    meshes = [o for o in every if cfg.keep(o)]
    extras = [o for o in every if not cfg.keep(o)]
    k = hk.normalise(rig, every, forward=cfg.forward, height=cfg.height,
                     centre=getattr(cfg, "centre", "origin"))
    _drop_empties()
    baked = {name: hk.scale_samples(s, k) for name, s in baked.items()}
    if hasattr(cfg, "reshape"):
        cfg.reshape(rig, meshes)
    palette = hk.recolour(meshes, hero, cfg.colour)

    clips = cfg.clips(rig, baked)
    missing = [c for c in CLIPS if c not in clips]
    if missing:
        raise RuntimeError(f"{hero}: clips not built: {missing}")
    parent, grip, forward = cfg.slot(rig, meshes, clips, extras)
    for o in extras:
        bpy.data.objects.remove(o)
    hk.add_slot(rig, parent, cfg.aim_sample(clips), grip, forward=forward)
    for name in list(bpy.data.actions):
        bpy.data.actions.remove(name)
    for name in CLIPS:
        hk.write_action(rig, name, clips[name])
    for o in meshes:
        o.name = f"{hero}_{o.name}"
    rig.name = f"{hero}_rig"
    blend = hk.export(rig, out_dir, hero)
    lo, hi = hk.pose_bounds(rig, meshes, clips["Idle"][0])
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
    print(f"HERO {hero}: idle height {hi.z - lo.z:.3f}, width {hi.x - lo.x:.3f}, {tris} tris, "
          f"{len(palette.colours)} colours, clips {[(n, len(clips[n])) for n in CLIPS]} -> {blend}")


def main(argv):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--hero", required=True, choices=sorted(HEROES))
    p.add_argument("--source", required=True, help="the source .glb/.blend (see the table above)")
    p.add_argument("--out", default="art/models")
    args = p.parse_args(argv)
    build(args.hero, args.source, args.out)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
