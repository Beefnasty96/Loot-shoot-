"""Builds the Franchi SPAS-12 (12 gauge, pump or gas-operated at the flick of a button
under the forend): the long alloy receiver, the barrel under its ventilated heat shield,
the magazine tube and its clamp, the big ribbed forend, the pistol grip, the ghost-ring
rear sight and blade front, and the folding steel stock with its hook (folded over the
top, and out).

Franchi's figures: 1,041 mm with the stock out, 820 mm folded, 546 mm (21.5 in) barrel,
4.4 kg empty, 8 shells in the tube.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/spas12_build.py <dir>
Writes <dir>/spas12.glb and spas12_dims.json.

Game nodes: Receiver (with the rear sight), Barrel (heat shield, tube, front sight), Bolt
(in the ejection port), Forend (it slides back 90 mm), Grip, Trigger, Selector,
StockFolded, StockOut. Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
MUZZLE_Y = 546.0
REC_Y0, REC_Y1 = MUZZLE_Y - 820.0, 16.0      # -274: the hinge at the back
BUTT_OUT = MUZZLE_Y - 1041.0                  # -495
REC_Z0, REC_Z1 = -42.0, 22.0
HW = 19.0
TUBE_Z, TUBE_R = -27.0, 13.0
SIGHT_Z = 32.0
FRONT_Y, PEEP_Y = 528.0, -70.0
FOREND_Y = (70.0, 292.0)
TRAVEL = 90.0
GRIP_RAKE = 20.0


def build():
    m = K.mats()
    ano, dark, poly, park, steel = m["anodized"], m["dark"], m["polymer"], m["parked"], m["gunmetal"]

    # ---------------- receiver.
    rec = K.slab("RecBody", [(REC_Y0 + 6.0, -20.0), (-236.0, REC_Z0), (REC_Y1, REC_Z0), (REC_Y1, REC_Z1 - 4.0), (REC_Y1 - 8.0, REC_Z1),
                             (REC_Y0 + 14.0, REC_Z1), (REC_Y0 + 6.0, 12.0)], HW, ano, bev=2.0)
    K.cut(rec, K.box("Port", HW - 4.0, HW + 1.0, -112.0, -30.0, -6.0, 13.0, dark))
    K.cut(rec, K.box("LoadingPort", -11.0, 11.0, -128.0, -24.0, REC_Z0 - 1.0, REC_Z0 + 5.0, dark))
    rs_base = K.block("RearBase", -9.0, 9.0, PEEP_Y - 10.0, PEEP_Y + 10.0, REC_Z1, REC_Z1 + 4.0, ano, bev=0.8)
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, ano, r_in=2.6, r_out=6.0, base_z=REC_Z1 + 3.0, hw=4.0, depth=3.0)
    hinge = K.pin_x("StockHinge", REC_Y0 + 8.0, 10.0, 7.0, -HW - 3.0, HW + 3.0, park)
    safety = K.pin_x("Safety", -150.0, -30.0, 3.5, -HW - 1.2, HW + 1.2, park)
    receiver = K.join([rec, rs_base, rs, hinge, safety], "Receiver")

    # ---------------- barrel, heat shield, magazine tube.
    tube_b = K.barrel("BarrelTube", [(REC_Y1 - 4.0, MUZZLE_Y, 11.0)], steel, dark, 9.2)
    mag_tube = K.cyl("MagTube", TUBE_R, REC_Y1 - 4.0, 516.0, ano, z=TUBE_Z, verts=16)
    cap = K.cyl("TubeCap", TUBE_R + 1.2, 508.0, 520.0, park, z=TUBE_Z, verts=16)
    clamp = K.slab("Clamp", [(470.0, TUBE_Z - 15.0), (482.0, TUBE_Z - 15.0), (482.0, 13.0), (470.0, 13.0)], 15.0, park, bev=2.0)
    shield = K.slab("HeatShield", [(REC_Y1, 4.0), (350.0, 4.0), (350.0, 20.0), (344.0, 25.0), (REC_Y1 + 6.0, 25.0), (REC_Y1, 20.0)], 16.5, park, bev=1.5)
    K.cut(shield, K.cyl("ShieldBore", 12.5, REC_Y1 - 2.0, 352.0, dark, verts=14))
    K.slots_x(shield, [(REC_Y1 + 26.0 + k * 31.0, REC_Y1 + 46.0 + k * 31.0, 8.0, 15.0) for k in range(10)], 20.0, dark)
    fs = K.slab("FrontSight", [(FRONT_Y - 12.0, 10.0), (FRONT_Y + 6.0, 10.0), (FRONT_Y + 3.0, SIGHT_Z), (FRONT_Y - 1.0, SIGHT_Z)], 1.6, park, bev=0.0)
    barrel = K.join([tube_b, mag_tube, cap, clamp, shield, fs], "Barrel")

    bolt = K.block("Bolt", -HW + 5.0, HW - 2.2, -114.0, -28.0, -7.0, 14.0, m["bright"], bev=0.5)

    # ---------------- forend: ribbed, wrapped round the tube and the barrel's underside.
    y0, y1 = FOREND_Y
    fe = K.soft("ForendBody", [(y0, TUBE_Z - 22.0), (y1 - 16.0, TUBE_Z - 22.0), (y1, TUBE_Z - 12.0), (y1, 2.0), (y0, 2.0)], 24.0, poly, rx=10.0, rz=8.0,
                keep=K.vertical)
    ribs = [K.block("ForendRib%d_%d" % (sx, k), sx * 23.4, sx * 25.2, y0 + 10.0 + k * 14.0, y0 + 17.0 + k * 14.0, TUBE_Z - 14.0, -4.0, poly, bev=0.8)
            for sx in (-1, 1) for k in range(15)]
    button = K.block("ModeButton", -6.0, 6.0, y0 + 20.0, y0 + 36.0, TUBE_Z - 25.0, TUBE_Z - 21.0, park, bev=0.8)
    forend = K.join([fe, button] + ribs, "Forend")

    front_top = (-172.0, REC_Z0)
    grip, frame = K.grip("GripBody", front_top, GRIP_RAKE, 96.0, 46.0, 15.0, poly, rx=6.0, rz=4.5, heel=3.0)
    guard = K.guard([(-118.0, REC_Z0), (-120.0, REC_Z0 - 26.0), (-130.0, REC_Z0 - 32.0), (-166.0, REC_Z0 - 32.0), (-176.0, REC_Z0 - 22.0)], 5.5, ano, thick=3.2)
    grip = K.join([grip, guard], "Grip")
    trig = K.trigger((-148.0, REC_Z0), park, length=22.0, hw=3.2)
    sel = K.block("Selector", -HW - 2.4, -HW + 0.2, -138.0, -124.0, REC_Z0 + 4.0, REC_Z0 + 10.0, park, bev=0.8)
    sel.name = "Selector"
    K.pivot(sel, (-HW - 1.0, -131.0, REC_Z0 + 7.0))

    # ---------------- stock: two steel arms and the butt with its hook.
    hy, hz = REC_Y0 + 8.0, 10.0

    def arms(name, path):
        obs = []
        for sx in (-1, 1):
            ob = K.flat(K.sweep("%sArm%d" % (name, sx), path, 4.0, 10.0, park))
            for v in ob.data.vertices:
                v.co.x += sx * 17.0 * K.S
            obs.append(ob)
        return obs
    out = arms("StockOut", [(hy, hz), (-330.0, 6.0), (BUTT_OUT + 8.0, -6.0)])
    butt = K.block("OutButt", -19.0, 19.0, BUTT_OUT, BUTT_OUT + 10.0, -74.0, 22.0, park, bev=2.0)
    pad = K.block("OutPad", -17.0, 17.0, BUTT_OUT - 5.0, BUTT_OUT + 1.0, -70.0, 18.0, m["rubber"], bev=2.0)
    hook = K.flat(K.sweep("OutHook", [(BUTT_OUT + 6.0, 22.0), (BUTT_OUT + 10.0, 52.0), (BUTT_OUT + 34.0, 64.0), (BUTT_OUT + 56.0, 56.0)], 20.0, 4.0, park))
    stock_out = K.join(out + [butt, pad, hook], "StockOut")
    fold = arms("StockFolded", [(hy, hz), (hy + 16.0, 34.0), (-60.0, 40.0), (150.0, 42.0)])
    fbutt = K.block("FoldButt", -19.0, 19.0, 146.0, 242.0, 38.0, 47.0, park, bev=2.0)
    fhook = K.flat(K.sweep("FoldHook", [(240.0, 44.0), (270.0, 40.0), (282.0, 22.0)], 20.0, 4.0, park))
    stock_folded = K.join(fold + [fbutt, fhook], "StockFolded")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, -70.0, 4.0))
    tf = (-143.0, REC_Z0 - 15.0)
    dims = K.base_dims(MUZZLE_Y, REC_Y0, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=21.5, length_out_mm=1041.0)
    dims.update({
        "wrist_front_top": [frame["front_top"][0] * K.S, frame["front_top"][1] * K.S], "wrist_angle_deg": GRIP_RAKE, "wrist_depth_m": 0.046,
        "wrist_width_m": 0.03, "trigger_face": [tf[0] * K.S, tf[1] * K.S], "forend_y": [y0 * K.S, y1 * K.S], "forend_center_z": (TUBE_Z + 4.0) * K.S,
        "forend_radius_m": 0.026, "forend_travel_m": TRAVEL * K.S, "tube_z_m": TUBE_Z * K.S,
    })
    return dims


if __name__ == "__main__":
    K.reset()
    dims = build()
    K.export(ASSET_DIR, "spas12", dims)
