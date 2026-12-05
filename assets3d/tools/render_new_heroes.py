"""Render the oblique sprites of the four roster heroes (bulwark, blitz, medic, striker) in one go.

Each hero is rendered by tools/art/render_sprites.py --oblique in its own Blender process, with its
gun, gun bone, figure size and frame size from HEROES below, so one command re-renders all four:

  python3 tools/art/render_new_heroes.py                       # all four into app/assets/art
  python3 tools/art/render_new_heroes.py medic --out /tmp/x    # one hero elsewhere
  python3 tools/art/render_new_heroes.py --measure             # framing table only, no renders

figure_px is the hero's idle figure height in px per 192 px of frame, the shipped heroes' scale
(Vex, Rook and Luna: 183 in a 192 frame, drawn tilePx * heroTiles tall). Striker is framed larger
so its slim build matches their mass, and Bulwark is 1.25x a hero. Every clip in FIT must stay
clear of the frame edge, so the frame grows past 192 (in steps of 8, up to MAX_SIZE) until it
holds them at full pixel density; only past MAX_SIZE does the figure render smaller. The table at
the end is what the game needs per hero:

  size        frame side in px (frames are square)
  draw_scale  draw the frame this many times the side of a shipped hero's 192 frame
  feet_px     px up from the frame's bottom edge to the ground point under the hero (the shipped
              heroes' frames have it at 32.5 of 192)

Needs Blender (BLENDER env var, default /Applications/Blender.app/Contents/MacOS/Blender) and the
models built by build_new_heroes.py and build_guns.py in art/models/.
"""

import argparse
import math
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BLENDER = os.environ.get("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")
BASE = 192  # the shipped heroes' frame side
MAX_SIZE = 256  # 360 frames of 256x256 decode to ~94 MB; larger frames cost too much memory
STEP = 8
MARGIN = 3  # px kept clear around the fitted clips

# hero -> gun model (art/models/<gun>.glb), gun length (world units), figure px per 192 frame.
HEROES = {
    "bulwark": {"gun": "shotgun", "gun_length": 1.4, "figure_px": round(183 * 1.25)},
    "blitz": {"gun": "grenade_launcher", "gun_length": 0.7, "figure_px": 183},
    "medic": {"gun": "ray_gun", "gun_length": 0.55, "figure_px": 183},
    "striker": {"gun": "rifle", "gun_length": 1.0, "figure_px": 194},  # slim: framed larger; rifle long to read
}

# Every hero is built with the same clips and the same gun slot (build_new_heroes.py).
ANIMS = ("idle=Idle:1", "run=Run:8", "fire=Fire:4", "dash=Dash:4", "q=Q:6", "f=F:6", "ult=Ult:8",
         "hit=Hit:2", "death=Death:6")
GUN_BONE = "handslot.r"
GUN_ANIMS = ("fire=Fire",)
# Clips kept clear of the frame edge by sizing the frame.
FIT = ("idle", "run", "fire", "hit", "q", "f", "ult", "dash")
# Clips kept whole by panning each frame instead: a falling body reaches a full length from the
# feet, which would otherwise shrink the hero for six frames.
PAN = ("death",)


def command(hero, out, size, figure_px, measure=False):
    """The Blender command line that renders [hero] into [out] in [size] px frames."""
    cfg = HEROES[hero]
    cmd = [BLENDER, "-b", "--python", os.path.join(ROOT, "tools/art/render_sprites.py"), "--",
           "--model", os.path.join(ROOT, "art/models", f"{hero}.blend"), "--hero", hero, "--out", out,
           "--oblique", "--size", str(size), "--idle", "Idle", "--figure-px", str(figure_px),
           "--gun", os.path.join(ROOT, "art/models", f"{cfg['gun']}.glb"), "--gun-bone", GUN_BONE,
           "--gun-rot", "0,0,0", "--gun-offset", "0,0,0", "--gun-length", str(cfg["gun_length"]),
           "--fit", ",".join(FIT), "--fit-margin", str(MARGIN), "--pan", ",".join(PAN)]
    for a in ANIMS:
        cmd += ["--anim", a]
    for a in GUN_ANIMS:
        cmd += ["--gun-anim", a]
    if measure:
        cmd.append("--measure")
    return cmd


def frame_size(reach, v_lo, v_hi):
    """The frame side (px) that holds a figure reaching [reach] px either side of the centre and
    spanning [v_lo]..[v_hi] px vertically (at BASE density), within BASE..MAX_SIZE."""
    need = max(2 * reach, v_hi - v_lo) + 2 * MARGIN
    return max(BASE, min(MAX_SIZE, STEP * math.ceil(need / STEP)))


def _blender(cmd, hero):
    run = subprocess.run(cmd, capture_output=True, text=True)
    lines = [l for l in run.stdout.splitlines() if l.startswith(("FIT", "FRAMING", "wrote"))]
    if run.returncode != 0 or not any(l.startswith("FRAMING") for l in lines):
        sys.stderr.write(run.stdout[-3000:] + run.stderr[-3000:])
        sys.exit(f"{hero}: render failed")
    return lines


def render(hero, out, measure=False):
    """Measures [hero] at BASE, picks its frame size, then renders it (unless [measure]).

    Returns {size, figure_px, draw_scale, feet_px}."""
    nominal = HEROES[hero]["figure_px"]
    fit = next(l for l in _blender(command(hero, out, BASE, nominal, measure=True), hero) if l.startswith("FIT"))
    m = re.search(r"reach ([\d.]+)px, v (-?[\d.]+)\.\.(-?[\d.]+)px", fit)
    size = frame_size(*(float(g) for g in m.groups()))
    if not measure:
        for name in os.listdir(out) if os.path.isdir(out) else ():
            if re.fullmatch(rf"{hero}_[a-z]+_d\d_\d+\.png", name):
                os.remove(os.path.join(out, name))  # no stale frames from an older clip length
    lines = _blender(command(hero, out, size, nominal, measure), hero)
    print("\n".join(lines))
    v = dict(re.findall(r"(\w+) ([\d.]+)", next(l for l in lines if l.startswith("FRAMING")).split(":", 1)[1]))
    real = float(v["figure_px"])
    return {
        "size": size,
        "figure_px": real,
        # A shipped frame drawn side h shows its 183 px figure h * 183/192 tall; this frame drawn
        # h * draw_scale shows its figure h * draw_scale * real/size tall, which must be h * nominal/192.
        "draw_scale": nominal * size / (BASE * real),
        "feet_px": float(v["feet_px"]),
    }


def main(argv):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("heroes", nargs="*", help=f"any of {sorted(HEROES)} (default: all four)")
    p.add_argument("--out", default=os.path.join(ROOT, "app/assets/art"))
    p.add_argument("--measure", action="store_true", help="print the framing only, render nothing")
    args = p.parse_args(argv)
    unknown = set(args.heroes) - set(HEROES)
    if unknown:
        p.error(f"unknown heroes {sorted(unknown)}; choose from {sorted(HEROES)}")
    table = {hero: render(hero, args.out, args.measure) for hero in args.heroes or list(HEROES)}
    print("\nhero      size  figure_px  draw_scale  feet_px")
    for hero, t in table.items():
        print(f"{hero:9} {t['size']:>4}  {t['figure_px']:>9.1f}  {t['draw_scale']:>10.3f}  {t['feet_px']:>7.1f}")


if __name__ == "__main__":
    main(sys.argv[1:])
