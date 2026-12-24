# Level textures

Drop texture files in here and generated levels add them to the pool they pick
walls, floors, ceilings and the rest from. No code changes needed: the next APK
build picks them up.

```
assets/textures/
  common/           used by every map type
  suburban_house/   only the suburban house
  school/           only the school
  bank/  capitol/  car_shop/  mall/  museum/  airplane/   (map types to come)
```

Inside each, one folder per surface:

| Folder | What it's used for | Default repeat |
|---|---|---|
| `walls/` | interior wall finish (paint, wallpaper, paneling) | 3.3 ft |
| `ceilings/` | ceilings | 2 ft |
| `floors/carpet/` | carpeted rooms (bedrooms, living, halls) | 2 ft |
| `floors/wood/` | hardwood (foyers, dining rooms) | 4 ft |
| `floors/tile/` | bathrooms | 2 ft |
| `floors/vinyl/` | kitchens, laundry | 2 ft |
| `exterior/siding/` | outside walls | 4 ft |
| `roofs/` | roofing | 4 ft |
| `ground/lawn/` | grass | 5 ft |
| `ground/concrete/` | driveways, walks, slabs | 4 ft |
| `ground/asphalt/` | the street | 4 ft |
| `fences/` | yard fences | 4 ft |
| `furniture/wood/` | wood finish on furniture and cabinets | 2 ft |
| `furniture/fabric/` | sofas, chairs (upholstery) | 1.6 ft |
| `counters/` | kitchen countertops | 2 ft |
| `exterior/brick/` | brick outside walls (the school) | 4 ft |
| `floors/terrazzo/` | terrazzo (school lobby and halls) | 4 ft |
| `walls/tile/` | glazed wall tile (restrooms, locker rooms, kitchens, the pool) | 2 ft |
| `floors/rubber/` | rubber stair treads and landings (school) | 2 ft |

Not every map type uses every folder yet (the suburban house uses all of them).

## File names

- `oak_planks.png`: one repeat uses the folder's default size.
- `oak_planks@4ft.png`: one repeat covers 4 ft. Also `@48in`, `@1.2m`, `@30cm`.
- `oak_planks_normal.png` (or `_n`): a normal map for `oak_planks`. It's optional.

Formats: PNG, JPG or WebP. Seamless (tileable) images work best, square with a
power-of-two size (512, 1024 or 2048 px; larger ones are scaled down to 2048).

Each uploaded texture is one more choice alongside the built-in ones, so the
more you add to a folder, the more often uploads come up.

The APK build runs `tools/textures/import_presets.py` so uploads are imported
for 3D: mipmaps on, mobile compression, normal maps as normal maps. If you add
files through the Godot editor, run it once yourself:
`python3 tools/textures/import_presets.py`.

## What's already here

`school/` has 91 more (painted concrete block, wall tile, brick, VCT,
terrazzo, hex/quarry/epoxy tile, gym maple, carpet, rubber treads, lay-in
ceiling tile, flat roofs, lot asphalt, sidewalk, desk laminate, velour) from
`tools/textures/make_school_textures.py`. At school, `walls/` is the painted
block, `floors/vinyl/` is VCT, `floors/wood/` is the gym floor and `ceilings/`
is lay-in ceiling tile. Some rooms look for words in the file name: restrooms
take "hex"/"ceramic" floor tile, the kitchen "quarry", locker rooms "epoxy",
the pool deck "pool" and its walls "mosaic", the gym "gym" and the stage
"stage". Wall paints named "maroon", "navy", "gold" or "glazed" only go in the
halls, and "drywall" only in offices.

`suburban_house/` has 61 original textures (with normal maps for the bumpy
ones) made by `tools/textures/make_textures.py`: run it again to rebuild them,
or edit it to add more.

## Where to get more

Free CC0 texture libraries (no attribution needed, fine to ship in the game):

- ambientCG — https://ambientcg.com
- Poly Haven — https://polyhaven.com/textures
- cgbookcase — https://www.cgbookcase.com

Download the colour ("diffuse" / "albedo" / "color") map, and the normal map
if there is one (use the "GL" / OpenGL normal if offered). Rename them to this
folder's rules, e.g. `oak_floor@4ft.png` and `oak_floor_normal@4ft.png`, and
drop them in the matching folder.

## cabin/

The home base's own textures (`tools/textures/make_cabin_textures.py`). They aren't part of the pools above: `CabinKit` loads them by name for the furniture, walls and floors.

## house/

The generated houses' furniture textures (`tools/textures/make_house_textures.py`): two more woods, ten upholstery fabrics, bedding, rugs, brick, and `hprint`, one sheet with the pictures, posters, packets and dials. Loaded by name like the cabin's, not part of the pools. To add a wood or fabric of your own to the houses, use `suburban_house/furniture/`.
