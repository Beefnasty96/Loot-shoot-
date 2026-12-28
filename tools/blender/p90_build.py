"""Builds the FN P90 (5.7x28mm bullpup): the moulded body with its two hand openings
(your firing hand's thumb through the rear one, your other thumb through the front
one, a lip under the muzzle to stop it sliding forward), the 50-round translucent
magazine lying flat along the top, the ring sight in its housing over the front, the
cocking handles either side, the selector disc under the trigger and the flash hider.
Empties drop out of the chute behind the grip.

FN's figures: 500 mm overall, 210 mm high, 55 mm wide, 263 mm (10.4 in) barrel,
2.6 kg empty, 900 rounds a minute.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/p90_build.py <dir>
Writes <dir>/p90.glb, p90_mag.glb and p90_dims.json.

Game nodes: Receiver, Barrel, Bolt (in the chute underneath), ChargingHandle, Optic
(the ring sight: its own part), Trigger, Selector, Magazine. Markers: Muzzle,
EjectionPort, SightFront, SightRear.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
MUZZLE_Y = 263.0
BUTT_Y = MUZZLE_Y - 500.0          # -237
NOSE_Y = 232.0
TOP_Z = 30.0
SIGHT_Z = 70.0                     # the ring sight's axis
SIGHT_Y0, SIGHT_Y1 = 78.0, 142.0
HW = 26.0
GRIP_RAKE = 12.0


def build():
    m = K.mats()
    poly, dark, steel, rubber = m["polymer"], m["dark"], m["gunmetal"], m["rubber"]
    smoke = K.material("MagSmoke", (0.1, 0.085, 0.06), rough=0.35, metal=0.0)

    # ---------------- body: the wide upper, and the narrower lower with the two openings.
    upper = K.soft("Upper", [(BUTT_Y + 4.0, -14.0), (NOSE_Y - 26.0, -14.0), (NOSE_Y, -8.0), (NOSE_Y, 18.0), (NOSE_Y - 20.0, TOP_Z), (BUTT_Y + 4.0, TOP_Z)],
                   HW, poly, rx=6.0, rz=4.0)
    lower_pts = [(NOSE_Y - 4.0, -10.0), (208.0, -30.0), (200.0, -84.0), (186.0, -90.0), (150.0, -92.0), (112.0, -104.0), (74.0, -104.0),
                 (56.0, -70.0), (30.0, -40.0), (-20.0, -36.0), (-70.0, -64.0), (-150.0, -98.0), (BUTT_Y + 6.0, -98.0), (BUTT_Y + 6.0, -10.0)]
    lower = K.soft("Lower", lower_pts[::-1], 17.0, poly, rx=6.0, rz=4.0)
    K.cut(lower, K.slab("FrontHole", [(156.0, -70.0), (188.0, -66.0), (190.0, -34.0), (152.0, -34.0)], 30.0, dark, bev=0.0))
    K.cut(lower, K.slab("RearHole", [(88.0, -80.0), (138.0, -74.0), (138.0, -30.0), (72.0, -30.0)], 30.0, dark, bev=0.0))
    K.cut(lower, K.box("Chute", -9.0, 9.0, -6.0, 26.0, -46.0, -30.0, dark))
    butt = K.soft("ButtPad", [(BUTT_Y, -98.0), (BUTT_Y + 10.0, -98.0), (BUTT_Y + 10.0, TOP_Z), (BUTT_Y, TOP_Z - 4.0)], HW - 1.0, rubber, rx=5.0, rz=3.0)
    cheek = K.soft("Cheek", [(BUTT_Y + 8.0, -92.0), (-150.0, -92.0), (-74.0, -58.0), (-74.0, -12.0), (BUTT_Y + 8.0, -12.0)], 22.0, poly, rx=6.0, rz=4.0)
    rails = [K.rail("SideRail%d" % sx, 150.0, 206.0, 8.0, m["anodized"], hw=8.5, h=5.0, x=sx * (HW - 0.5), side=sx) for sx in (-1, 1)]
    sling = K.pin_x("SlingPin", BUTT_Y + 22.0, 4.0, 3.0, -HW - 1.0, HW + 1.0, steel)
    receiver = K.join([upper, lower, butt, cheek, sling] + rails, "Receiver")

    barrel = K.barrel("BarrelTube", [(NOSE_Y - 6.0, MUZZLE_Y - 24.0, 7.5)], steel, dark, 2.9)
    hider = K.hex_y("FlashHider", 9.0, MUZZLE_Y - 26.0, MUZZLE_Y, steel, n=8)
    K.cut(hider, K.cyl("HiderBore", 4.4, MUZZLE_Y - 16.0, MUZZLE_Y + 1.0, dark, verts=8))
    barrel = K.join([barrel, hider], "Barrel")

    bolt = K.block("Bolt", -8.0, 8.0, -4.0, 24.0, -30.0, -18.0, m["bright"], bev=0.5)
    ch = K.join([K.block("Ch%d" % sx, sx * (HW - 1.0), sx * (HW + 5.0), 158.0, 174.0, 14.0, 24.0, poly, bev=1.5) for sx in (-1, 1)], "ChargingHandle")
    K.pivot(ch, (0.0, 166.0, 19.0))

    # ---------------- the ring sight: a housing on two legs, a short tube, glass each end.
    base = K.soft("SightBase", [(SIGHT_Y0 - 14.0, TOP_Z - 2.0), (SIGHT_Y1 + 22.0, TOP_Z - 2.0), (SIGHT_Y1 + 8.0, SIGHT_Z - 13.0), (SIGHT_Y0 - 4.0, SIGHT_Z - 13.0)],
                  11.0, poly, rx=3.0, rz=2.0)
    tube = K.tube("SightTube", 15.0, 11.5, SIGHT_Y0, SIGHT_Y1, poly, z=SIGHT_Z, seg=18)
    # (No glass in it: the game draws the circle and dot, and you look straight through.)
    # Back-up notch and post on the housing's left shoulder.
    bu0 = K.block("BackupRear", -17.0, -12.0, SIGHT_Y0, SIGHT_Y0 + 4.0, SIGHT_Z + 8.0, SIGHT_Z + 15.0, poly, bev=0.5)
    bu1 = K.block("BackupFront", -15.5, -13.5, SIGHT_Y1 - 4.0, SIGHT_Y1, SIGHT_Z + 8.0, SIGHT_Z + 15.0, poly, bev=0.3)
    optic = K.join([base, tube, bu0, bu1], "Optic")
    # The glass the game draws the circle and dot on: its own node, "Lens", under the Optic.
    glass = K.material("Glass", (0.25, 0.32, 0.36), rough=0.05, metal=0.0)
    bsdf = next(n for n in glass.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Alpha"].default_value = 0.12
    if hasattr(glass, "surface_render_method"):
        glass.surface_render_method = "BLENDED"
    seg = 18
    ym = (SIGHT_Y0 + SIGHT_Y1) / 2.0
    lens = K.from_data("Lens", [(11.6 * math.cos(2 * math.pi * i / seg), ym, SIGHT_Z + 11.6 * math.sin(2 * math.pi * i / seg)) for i in range(seg)],
                       [list(range(seg))], glass)
    K.child(lens, optic)

    trig = K.trigger((128.0, -30.0), poly, length=24.0, hw=4.0, sweep_fwd=4.0)
    sel = K.cyl("Selector", 9.0, -4.0, 0.0, poly, verts=14)
    for v in sel.data.vertices:                       # lay the disc flat under the trigger
        y, z = v.co.y, v.co.z
        v.co.y, v.co.z = z + 124.0 * K.S, y - 76.0 * K.S
    sel.name = "Selector"
    K.pivot(sel, (0.0, 124.0, -78.0))

    # ---------------- magazine: flat along the top, see-through.
    mag_body = K.soft("MagBody", [(-176.0, TOP_Z), (48.0, TOP_Z), (60.0, TOP_Z + 8.0), (56.0, TOP_Z + 19.0), (-176.0, TOP_Z + 19.0)], HW - 1.5, smoke,
                      rx=5.0, rz=4.0)
    mag_end = K.block("MagEnd", -HW + 2.0, HW - 2.0, -182.0, -172.0, TOP_Z, TOP_Z + 19.5, poly, bev=1.5)
    mag = K.join([mag_body, mag_end], "Magazine")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, SIGHT_Y1, SIGHT_Z), (0.0, SIGHT_Y0, SIGHT_Z), (0.0, 10.0, -44.0))
    tf = (131.0, -46.0)
    frame = {"front_top": [78.0 + 4.3, -30.0 + 20.0], "angle": GRIP_RAKE, "depth": 34.0}
    return K.base_dims(MUZZLE_Y, BUTT_Y, (0.0, SIGHT_Y1, SIGHT_Z), (0.0, SIGHT_Y0, SIGHT_Z), barrel_in=10.4, height_mm=210.0,
                       knob=[-(HW + 2.0) * K.S, 166.0 * K.S, 19.0 * K.S], optic_at=[0.0, SIGHT_Z * K.S, -SIGHT_Y0 * K.S],
                       vfg={"y": 146.0, "z_top": -30.0, "len": 56.0, "r": 9.0, "rake": 0.0},
                       **K.hold(frame, 30.0, (150.0, 190.0), 24.0, -50.0, tf, (-60.0, TOP_Z))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "p90", dims, mag=("p90_mag", mag))
