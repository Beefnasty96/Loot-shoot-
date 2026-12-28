"""Give every gun the same finishes: one shared set of textures and one palette.

Each gun was built with its own flat colours (wood from cream to orange, steels with
roughness and metal values all over); only the 1911s had finish textures. This goes
through every weapon .glb (no Blender needed) and, for each material it knows by name:

  - sets the colour, roughness and metal of its finish class (PALETTE: walnut, birch,
    AK laminate, bakelite, blued, black oxide, parkerized, gunmetal, worn and bright steel,
    stainless, anodized, polymer, rubber, brass ...), and
  - maps that class's shared texture from assets/weapons/finish/ onto every part that
    uses it: box-projected in the gun's own space (the way the 1911s were), u along the
    barrel, so grain and brush marks run lengthwise and every gun has the same detail
    per millimetre.

The textures are referenced, not embedded ("../finish/wood.png"), so all guns share
them. Materials that already have their own colour texture (the 1911s' finishes, roll
marks and grips, the STANAG body, the MP5's drum) are left alone; ones with only a
normal map (Glock and M9 grip texture, the Python's checkering) get the palette colour
and keep their map. Paint dots, glass, lenses, the grenades and charges are not touched.

Run it again after rebuilding any gun (it gives the same file when nothing changed):
  python3 tools/weapons/apply_finishes.py            # every gun, magazine and part
  python3 tools/weapons/apply_finishes.py akm m14    # only the files whose path has these words
  python3 tools/weapons/apply_finishes.py --check    # change nothing; fail if any gun isn't up to date

It also writes assets/weapons/finish/finishes.json, the list of classes and the material
names in each, which tools/tests/gun_finish_test.gd checks every gun against.
"""
import glob
import hashlib
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb import Glb  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
WEAPONS = os.path.join(ROOT, "assets", "weapons")
SKIP_FILES = ("steyr_aug_a1_low-poly", "kabar", "dynamite", "c4_charge", "clacker", "m67")

## Shared textures: file, metres one repeat covers along the barrel and across, normal
## map and its strength. The textures are pale; a material's colour is divided by the
## texture's own average colour, so the palette colour is what the part averages to.
FINISH = {
    "wood": ("wood", (0.24, 0.06), "wood_n", 0.6),
    "bakelite": ("bakelite", (0.08, 0.08), None, 0.0),
    "blued": ("steel_blued", (0.09, 0.09), None, 0.0),
    "matte": ("steel_matte", (0.045, 0.045), "steel_matte_n", 0.35),
    "brushed": ("steel_brushed", (0.07, 0.07), None, 0.0),
    "polymer": ("polymer", (0.04, 0.04), "polymer_n", 0.5),
}
_MEAN = {}


def texture_mean(file):
    """The texture's average colour, linear."""
    if file not in _MEAN:
        from PIL import Image
        a = np.asarray(Image.open(os.path.join(WEAPONS, "finish", file + ".png")).convert("RGB"), np.float64) / 255.0
        _MEAN[file] = srgb_to_linear(a).reshape(-1, 3).mean(0)
    return _MEAN[file]

## Finish classes: texture, colour (sRGB hex, None = keep the material's own), roughness, metal.
PALETTE = {
    "walnut": ("wood", "#5c3b24", 0.55, 0.0),
    "birch": ("wood", "#8a5a30", 0.5, 0.0),
    "ak_wood": ("wood", "#7f4521", 0.42, 0.0),
    "bakelite": ("bakelite", "#55301f", 0.45, 0.05),
    "blued": ("blued", "#30333b", 0.38, 0.55),
    "black": ("matte", "#2e2f33", 0.52, 0.45),
    "parkerized": ("matte", "#424541", 0.62, 0.35),
    "gunmetal": ("brushed", "#4b4e53", 0.45, 0.6),
    "worn": ("brushed", "#5e6064", 0.42, 0.6),
    "bright": ("brushed", "#b6b7ba", 0.3, 0.8),
    "stainless": ("brushed", "#c6c7ca", 0.32, 0.35),
    "polished": ("brushed", "#d4d5d8", 0.22, 0.4),
    "anodized": ("matte", "#242528", 0.5, 0.35),
    "dark": ("matte", "#1f1f21", 0.75, 0.2),
    "polymer": ("polymer", "#2c2c2e", 0.8, 0.0),
    "polymer_dark": ("polymer", "#1d1d1f", 0.82, 0.0),
    "rubber": ("polymer", "#262627", 0.95, 0.0),
    "fde": ("polymer", "#a8977c", 0.72, 0.0),
    "fde_alu": ("matte", "#a5947a", 0.55, 0.2),
    "brass": ("brushed", "#c9a85e", 0.35, 0.8),
    "copper": ("brushed", "#b07a54", 0.38, 0.8),
    "polymer_own": ("polymer", None, 0.8, 0.0),
}

CLASSES = {
    "walnut": "GarandWalnut M14Walnut M97Walnut M97Slide MarlinWalnut ThompsonWood K98Walnut PyWalnut WalnutStock",
    "birch": "PPShWood StgWood",
    "ak_wood": "AkWood",
    "bakelite": "MP40Bakelite",
    "blued": "K98Blued MarlinBlued M97Blued M97Case Blued PPShBlued AkSteel",
    "black": "MP40Black ThompsonBlack StgSteel SaigaSteel FalBlack HKBlack ScarBlack MatteBlack M9Slide M9Frame GlockSlide "
             "UmpSteel DeagleSteel MountSteel ClampSteel StockWire ShieldBlack CanBlack SightBlack TriggerBlack bolt Steyr_AUG_A1_3_Material_1",
    "parkerized": "GarandParkerized M14Parkerized Parkerized MacGray M97Shield MagSteel",
    "worn": "M97Worn GarandSteel M14Steel StgBright CarrierSteel finish_secondary",
    "gunmetal": "FalSteel ScarSteel MP40Steel SightSteel PPShWorn ThompsonSteel M9Medal BarrelSteel Steyr_AUG_A1_3_Material_2",
    "bright": "BoltSteel K98Bolt SaigaBright chromed ScrewSteel BarrelSS finish_bright Steyr_AUG_A1_3_Material_4 Steyr_AUG_A1_3_Material_10",
    "stainless": "PyStainless PyShieldShade Stainless",
    "polished": "PyPolished",
    "anodized": "Anodized Anodised finish finish_dark finish_alu TriggerAlu",
    "dark": "GarandDark M14Dark K98Dark M97Dark MarlinDark MP40Dark PPShDark SaigaDark StgDark ThompsonDark FalDark Inside FalInside "
            "PPShInside ScarInside Bore FHInside Recess",
    "polymer_dark": "polymer polymer_rough",
    "polymer": "Polymer GlockFrame GlockGrip M9Grips MagPolymer FalPolymer SaigaPolymer Synthetic UmpPolymer "
               "GripPolymer SightPolymer LoaderBlack Overmould StanagFloor",
    "rubber": "Rubber UmpRubber RecoilPad MarlinPad PadRubber Nylon",
    "fde": "ScarFDE",
    "fde_alu": "ScarFDEAlu",
    "brass": "Brass Bead M97Bead MarlinBrass GarandBrass PyMedal StanagBrass",
    "copper": "GarandCopper StanagBullet Copper",
    "polymer_own": "Steyr_AUG_A1_3_Material_3 Steyr_AUG_A1_3_Material_6 Steyr_AUG_A1_3_Material_7 Steyr_AUG_A1_3_Material_8 "
                   "StanagFollower Sleeve MagSmoke Canvas HullRed",
}
CLASS_OF = {name: cls for cls, names in CLASSES.items() for name in names.split()}

L_AXIS, U_AXIS, S_AXIS = 2, 1, 0          # every gun points along z, y is up


def srgb_to_linear(c):
    c = np.asarray(c, np.float64)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def hex_linear(h):
    h = h.lstrip("#")
    return srgb_to_linear([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def texture_index(js, file, normal=False):
    """The glTF texture for a shared finish file (added once; images by relative uri)."""
    uri = "../finish/%s.png" % file
    images = js.setdefault("images", [])
    for i, im in enumerate(images):
        if im.get("uri") == uri:
            img = i
            break
    else:
        images.append({"uri": uri, "name": file})
        img = len(images) - 1
    samplers = js.setdefault("samplers", [])
    want = {"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}
    if want not in samplers:
        samplers.append(want)
    smp = samplers.index(want)
    textures = js.setdefault("textures", [])
    for i, t in enumerate(textures):
        if t.get("source") == img and t.get("sampler") == smp:
            return i
    textures.append({"source": img, "sampler": smp})
    return len(textures) - 1


def set_material(js, m):
    """Give a material its class's finish. Returns the finish key to map (None = leave
    the parts' UVs alone)."""
    cls = CLASS_OF.get(m.get("name", ""))
    pbr = m.setdefault("pbrMetallicRoughness", {})
    ours = pbr.get("baseColorTexture", {}).get("extras", {}).get("finish")
    if cls is None or ("baseColorTexture" in pbr and not ours):
        return None
    fin, colour, rough, metal = PALETTE[cls]
    file, _tile, nfile, nscale = FINISH[fin]
    mean = texture_mean(file)
    own_normal = "normalTexture" in m and not m["normalTexture"].get("extras", {}).get("finish")
    if colour is None:
        # Keep the material's own colour (kept in extras so a second run starts from it).
        own = m.setdefault("extras", {}).setdefault("own_colour", [float(x) for x in pbr.get("baseColorFactor", [1, 1, 1, 1])[:3]])
        lin = np.array(own)
    else:
        lin = hex_linear(colour)
    pbr["roughnessFactor"] = rough
    pbr["metallicFactor"] = metal
    if own_normal:
        # Its own normal map uses the part's UVs (grip texture, checkering): colour only.
        pbr["baseColorFactor"] = [round(float(x), 5) for x in lin] + [1.0]
        return None
    pbr["baseColorFactor"] = [round(float(min(1.0, x)), 4) for x in lin / mean] + [1.0]
    pbr["baseColorTexture"] = {"index": texture_index(js, file), "extras": {"finish": fin}}
    if nfile:
        m["normalTexture"] = {"index": texture_index(js, nfile), "scale": nscale, "extras": {"finish": fin}}
    else:
        m.pop("normalTexture", None)
    return fin


def map_primitive(g, prim, world, tile, shift):
    """Box-project the primitive's UVs in gun space (per face, so no stretching where the
    projection turns): u along the barrel."""
    if prim.get("mode", 4) != 4:
        return
    attrs = prim["attributes"]
    n = g.acc[attrs["POSITION"]].shape[0]
    idx = g.acc[prim["indices"]].ravel().astype(np.int64) if "indices" in prim else np.arange(n)
    names = [k for k in sorted(attrs) if k not in ("TEXCOORD_0", "TANGENT")]
    corner = {k: g.acc[attrs[k]][idx] for k in names}
    pos = corner["POSITION"].astype(np.float64) @ world[:3, :3].T + world[:3, 3]
    tri = pos.reshape(-1, 3, 3)
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    if "NORMAL" in corner:
        # A sliver with no area: go by its vertex normals.
        vn = (corner["NORMAL"].astype(np.float64) @ world[:3, :3].T).reshape(-1, 3, 3).sum(1)
        fn = np.where((np.abs(fn).sum(1) < 1e-14)[:, None], vn, fn)
    dom = np.repeat(np.argmax(np.abs(fn), axis=1), 3)
    u = np.where(dom == L_AXIS, pos[:, S_AXIS], pos[:, L_AXIS])
    v = np.where(dom == U_AXIS, pos[:, S_AXIS], pos[:, U_AXIS])
    v = np.where(dom == L_AXIS, pos[:, U_AXIS], v)
    uv = np.stack([u / tile[0] + shift[0], v / tile[1] + shift[1]], 1)
    uv = (np.round(uv * 4096.0) / 4096.0).astype(np.float32)
    corner["TEXCOORD_0"] = uv
    names.append("TEXCOORD_0")
    packed = np.concatenate([np.ascontiguousarray(corner[k]).view(np.uint8).reshape(len(idx), -1) for k in names], 1)
    _uniq, first, inverse = np.unique(np.ascontiguousarray(packed).view([("", np.void, packed.shape[1])]).ravel(), return_index=True, return_inverse=True)
    # Keep the vertices in the order they first appear (np.unique sorts by bytes).
    order = np.argsort(first)
    rank = np.empty_like(order)
    rank[order] = np.arange(len(order))
    first = first[order]
    new_idx = rank[inverse.ravel()]
    new_attrs = {}
    for k in names:
        old = g.js["accessors"][attrs[k]] if k in attrs else {}
        new_attrs[k] = g.add_accessor(corner[k][first], old.get("normalized", False))
    prim["attributes"] = new_attrs
    prim["indices"] = g.add_accessor(new_idx.astype(np.uint16 if len(first) < 65536 else np.uint32))


def process(path, check=False):
    g = Glb(path)
    js = g.js
    before = hashlib.sha1(open(path, "rb").read()).hexdigest()
    fin_of = {i: set_material(js, m) for i, m in enumerate(js.get("materials", []))}
    if not any(fin_of.values()) and not any(CLASS_OF.get(m.get("name", "")) for m in js.get("materials", [])):
        return "none"
    world = g.world_matrices()
    done = set()
    for ni, node in enumerate(js.get("nodes", [])):
        if "mesh" not in node:
            continue
        for pi, prim in enumerate(js["meshes"][node["mesh"]]["primitives"]):
            fin = fin_of.get(prim.get("material", -1))
            if not fin or (node["mesh"], pi) in done:
                continue
            done.add((node["mesh"], pi))
            h = hashlib.sha1(node.get("name", str(ni)).encode()).digest()
            map_primitive(g, prim, world[ni], FINISH[fin][1], (h[0] / 256.0, h[1] / 256.0))
    tmp = path + ".tmp"
    g.save(tmp)
    after = hashlib.sha1(open(tmp, "rb").read()).hexdigest()
    if check or after == before:
        os.remove(tmp)
    else:
        os.replace(tmp, path)
    return "same" if after == before else "changed"


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    stale = []
    for path in sorted(glob.glob(os.path.join(WEAPONS, "*", "*.glb"))):
        rel = os.path.relpath(path, WEAPONS)
        if any(s in rel for s in SKIP_FILES) or (args and not any(a in rel for a in args)):
            continue
        res = process(path, check)
        if res == "changed":
            stale.append(rel)
        if res != "none" and not check:
            print("   %-44s %s" % (rel, res))
    table = {cls: {"texture": FINISH[PALETTE[cls][0]][0], "colour": PALETTE[cls][1], "roughness": PALETTE[cls][2],
                   "metallic": PALETTE[cls][3], "materials": sorted(CLASSES[cls].split())} for cls in sorted(PALETTE)}
    text = json.dumps(table, indent=1, sort_keys=True) + "\n"
    listing = os.path.join(WEAPONS, "finish", "finishes.json")
    if not os.path.exists(listing) or open(listing).read() != text:
        if check:
            stale.append("finish/finishes.json")
        else:
            open(listing, "w").write(text)
    if check and stale:
        print("not up to date (run tools/weapons/apply_finishes.py):", ", ".join(stale))
        sys.exit(1)
    print("%d changed" % len(stale))


if __name__ == "__main__":
    main()
