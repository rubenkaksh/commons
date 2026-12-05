# assets3d

Shared rigged 3D characters, built for Vidanta and reusable in Vakund.

## Models

| File | Source | Look | Licence |
|---|---|---|---|
| `models/medic.glb` | Quaternius Animated Robot | White robot with teal trim and a big dome head | CC0 |
| `models/striker.glb` | Thola "Sci-fi lowpoly character", chibified | Violet armour with lavender plates, a lime glow stripe and a big, broad helmet | CC BY 4.0, credit required |

The `.blend` next to each `.glb` is the editable source. Both models are Z-up in Blender and Y-up in
glTF, face -Y in Blender (forward in glTF), and stand with their feet at the origin. They are about
2.2–2.3 units tall. Shading is flat and colour comes from materials, with no textures.

Each model has one armature with 9 clips: `Idle`, `Run`, `Fire`, `Dash`, `Q`, `F`, `Ult`, `Hit` and
`Death`. `Idle` and `Run` loop. The other clips play once, and `Death` ends on the floor. A
`handslot.r` bone marks the right-hand grip for attaching a weapon, with the barrel pointing forward.

## Vakund reuse: two player models

Use medic and striker as the two players. Vakund needs five clips:

| Vakund state | Clip | Notes |
|---|---|---|
| idle | `Idle` | loop |
| run | `Run` | loop; scale the playback rate to ground speed |
| hit | `Hit` | short flinch, one shot |
| death | `Death` | one shot; hold the last frame |
| kick | `Fire` | plays as the kick. It is a short, sharp forward push. Hide or skip the weapon and play only its first half if a faster kick reads better |

Ignore `Dash`, `Q`, `F` and `Ult`, or use them as emotes.

In Flame or Flutter, either use the glb as is, or render sprites with `tools/render_sprites.py`
(oblique 8-direction views). In Godot or another engine, import the glb directly; the clip names
survive the import.

## Tools

- `tools/hero_kit.py`: shared helpers for normalising, recolouring, posing, authoring clips and exporting.
- `tools/build_new_heroes.py`: builds the heroes from the source packs. Source paths are passed as
  arguments, and the script is idempotent. Run it with
  `Blender -b --python tools/build_new_heroes.py -- --hero medic --source <pack.glb> --out models`.
- `tools/build_guns.py`: normalises gun glbs, with the barrel on +Y and Fire, Recoil and Reload actions.
- `tools/render_sprites.py`: renders the oblique 8-direction sprites (`--oblique`). `--fit <clips>`
  grows the frame so those clips never touch its edge, and `--pan <clips>` slides the camera per frame
  instead (used for `Death`, so a fallen body stays whole).
- `tools/render_new_heroes.py`: the Vidanta driver. It renders each hero with its gun, gun length,
  figure size and frame size from one table, and prints the frame size, draw scale and ground point
  the game needs. It expects Vidanta's layout (`art/models/`, `app/assets/art/`), so copy the
  `HEROES` table and command from it rather than running it here. Medic renders in 256 px frames at
  the 183 px figure scale; striker in 216 px frames at 194 px, so its slim figure matches the other
  heroes' on-screen mass.

The tools are kept in sync with `vidanta/tools/art/`, which holds the canonical copy.

## Attribution (required)

Any build that ships `striker.glb` must credit:

> Sci-fi lowpoly character by Thola studio – CC BY 4.0

The medic needs no attribution (CC0), though crediting Quaternius is courteous. `SOURCES.tsv` holds
the licence rows.
