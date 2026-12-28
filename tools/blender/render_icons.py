"""Renders inventory icons (transparent PNG, 64 px per grid square) for gear, the magazine and weapons.

Usage: python3 render_icons.py <repo_root>
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = os.path.abspath(sys.argv[1])
OUT = os.path.join(ROOT, "assets", "icons")
CELL = 64

# id: (footprint w,h, view direction (from), tint, keep only +X half)
GEAR = {
    "tshirt": ((2, 2), (0.0, -1, 0.15), (0.5, 0.52, 0.45), False),
    "jacket": ((3, 3), (0.25, -1, 0.15), (0.33, 0.36, 0.22), False),
    "pants": ((2, 3), (0.2, -1, 0.1), (0.55, 0.5, 0.36), False),
    "boots": ((2, 2), (1, -0.6, 0.35), (0.36, 0.24, 0.15), True),
    "gloves": ((1, 1), (0.2, -0.3, 1), (0.15, 0.15, 0.15), True),
    "beanie": ((1, 1), (0.3, -1, 0.4), (0.33, 0.36, 0.22), False),
    "vest": ((3, 3), (0.2, -1, 0.15), (0.5, 0.4, 0.27), False),
    "cap": ((2, 1), (0.6, -1, 0.4), (0.16, 0.2, 0.33), False),
    "backpack": ((4, 4), (-0.4, 1, 0.25), (0.62, 0.53, 0.38), False),
    "plate_carrier": ((3, 3), (0.35, -1, 0.2), (0.5, 0.4, 0.27), False),
    "plate_carrier_lp": ((3, 3), (0.35, -1, 0.2), (0.12, 0.12, 0.13), False),
    "longsleeve": ((2, 2), (0.0, -1, 0.15), (0.16, 0.2, 0.33), False),
    "tank_top": ((1, 2), (0.0, -1, 0.15), (0.85, 0.85, 0.82), False),
    "flannel": ((2, 2), (0.15, -1, 0.15), (0.55, 0.12, 0.1), False),
    "buttonup": ((2, 2), (0.15, -1, 0.15), (0.55, 0.65, 0.8), False),
    "combat_shirt": ((2, 2), (0.15, -1, 0.15), (0.5, 0.43, 0.32), False),
    "hoodie": ((2, 3), (0.2, -1, 0.15), (0.45, 0.46, 0.47), False),
    "windbreaker": ((2, 2), (0.2, -1, 0.15), (0.16, 0.2, 0.33), False),
    "puffer": ((3, 3), (0.2, -1, 0.15), (0.12, 0.12, 0.13), False),
    "softshell": ((2, 3), (0.2, -1, 0.15), (0.5, 0.4, 0.27), False),
    "work_jacket": ((3, 3), (0.2, -1, 0.15), (0.36, 0.24, 0.15), False),
    "coveralls": ((3, 3), (0.15, -1, 0.1), (0.16, 0.2, 0.33), False),
    "hivis": ((2, 2), (0.2, -1, 0.15), (0.8, 0.95, 0.15), False),
    "jeans": ((2, 3), (0.2, -1, 0.1), (0.3, 0.38, 0.55), False),
    "shorts": ((2, 2), (0.2, -1, 0.1), (0.55, 0.5, 0.36), False),
    "sweatpants": ((2, 3), (0.2, -1, 0.1), (0.45, 0.46, 0.47), False),
    "combat_pants": ((2, 3), (0.2, -1, 0.1), (0.33, 0.36, 0.22), False),
    "sneakers": ((2, 2), (1, -0.6, 0.35), (0.85, 0.85, 0.82), True),
    "tac_boots": ((2, 2), (1, -0.6, 0.35), (0.5, 0.4, 0.27), True),
    "balaclava": ((1, 1), (0.3, -1, 0.2), (0.12, 0.12, 0.13), False),
    "bandana": ((1, 1), (0.3, -1, 0.2), (0.55, 0.12, 0.1), False),
    "belt": ((1, 2), (0.3, -1, 0.5), (0.36, 0.24, 0.15), False),
    "battle_belt": ((3, 2), (0.3, -1, 0.5), (0.5, 0.4, 0.27), False),
    "boonie": ((2, 1), (0.6, -1, 0.4), (0.33, 0.36, 0.22), False),
    "hardhat": ((2, 2), (0.6, -1, 0.4), (0.9, 0.75, 0.1), False),
    "sunglasses": ((1, 1), (0.3, -1, 0.15), (0.12, 0.12, 0.13), False),
    "shooting_glasses": ((1, 1), (0.3, -1, 0.15), (0.12, 0.12, 0.13), False),
    "polo": ((2, 2), (0.0, -1, 0.15), (0.16, 0.2, 0.33), False),
    "sweater": ((2, 2), (0.0, -1, 0.15), (0.85, 0.8, 0.68), False),
    "dress_shirt": ((2, 2), (0.0, -1, 0.15), (0.55, 0.65, 0.8), False),
    "jersey": ((2, 2), (0.0, 1, 0.15), (0.12, 0.25, 0.6), False),
    "denim_jacket": ((2, 3), (0.2, -1, 0.15), (0.3, 0.38, 0.55), False),
    "leather_jacket": ((3, 3), (0.2, -1, 0.15), (0.1, 0.1, 0.11), False),
    "parka": ((3, 4), (0.2, -1, 0.15), (0.33, 0.36, 0.22), False),
    "fleece": ((2, 3), (0.2, -1, 0.15), (0.45, 0.46, 0.47), False),
    "bomber": ((2, 3), (0.2, -1, 0.15), (0.33, 0.36, 0.22), False),
    "rain_jacket": ((2, 2), (0.2, -1, 0.15), (0.9, 0.75, 0.1), False),
    "blazer": ((3, 3), (0.2, -1, 0.15), (0.22, 0.22, 0.24), False),
    "chinos": ((2, 3), (0.2, -1, 0.1), (0.6, 0.52, 0.36), False),
    "dress_pants": ((2, 3), (0.2, -1, 0.1), (0.22, 0.22, 0.24), False),
    "overalls": ((3, 3), (0.15, -1, 0.1), (0.3, 0.38, 0.55), False),
    "hiking_boots": ((2, 2), (1, -0.6, 0.35), (0.36, 0.24, 0.15), True),
    "dress_shoes": ((2, 2), (1, -0.6, 0.35), (0.08, 0.08, 0.08), True),
    "cowboy_boots": ((2, 3), (1, -0.6, 0.35), (0.45, 0.3, 0.18), True),
    "neck_gaiter": ((1, 1), (0.3, -1, 0.2), (0.12, 0.12, 0.13), False),
    "med_mask": ((1, 1), (0.3, -1, 0.2), (0.55, 0.72, 0.85), False),
    "work_gloves": ((1, 1), (0.2, -0.3, 1), (0.6, 0.5, 0.35), True),
    "fingerless_gloves": ((1, 1), (0.2, -0.3, 1), (0.12, 0.12, 0.13), True),
    "bucket_hat": ((2, 1), (0.6, -1, 0.4), (0.6, 0.52, 0.36), False),
    "cowboy_hat": ((3, 2), (0.6, -1, 0.4), (0.5, 0.4, 0.27), False),
    "gas_mask": ((2, 2), (0.6, -1, 0.2), (0.12, 0.12, 0.13), False),
    "ear_pro": ((2, 2), (0.3, -1, 0.3), (0.12, 0.12, 0.13), False),
    "sling_bag": ((2, 2), (-0.4, 1, 0.25), (0.12, 0.12, 0.13), False),
    "bookbag": ((3, 3), (-0.4, 1, 0.25), (0.16, 0.2, 0.33), False),
    "assault_pack": ((4, 4), (-0.4, 1, 0.25), (0.5, 0.4, 0.27), False),
    "hiking_pack": ((4, 5), (-0.4, 1, 0.25), (0.2, 0.45, 0.25), False),
    "hydration_pack": ((2, 3), (-0.4, 1, 0.25), (0.12, 0.12, 0.13), False),
    "rucksack": ((4, 5), (-0.4, 1, 0.25), (0.33, 0.36, 0.22), False),
}

# The factions' gear (faction_gear_build.py): the same, plus the second and the trim colour.
_K, _W, _BR, _ST, _GO = (0.07, 0.07, 0.07), (0.88, 0.87, 0.84), (0.8, 0.6, 0.25), (0.62, 0.63, 0.66), (0.85, 0.65, 0.22)
_SADDLE, _INK = (0.45, 0.27, 0.14), (0.13, 0.135, 0.17)
FACTION_GEAR = {
    # Night vision helmets (nvg_build.py): shell, goggles (second colour), lens glass (trim).
    "nvg_helmet_1": ((2, 2), (0.8, -1, 0.25), (0.5, 0.4, 0.27), (0.11, 0.11, 0.12), (0.12, 0.25, 0.18)),
    "nvg_helmet_2": ((2, 2), (0.8, -1, 0.25), (0.33, 0.34, 0.24), (0.11, 0.11, 0.12), (0.12, 0.25, 0.18)),
    "nvg_helmet_3": ((2, 2), (0.8, -1, 0.25), (0.12, 0.12, 0.13), (0.2, 0.2, 0.21), (0.2, 0.24, 0.3)),
    # WWII (ww2_gear_build.py)
    "stahlhelm": ((2, 2), (0.8, -1, 0.3), (0.33, 0.35, 0.29), (0.12, 0.12, 0.11), (0.3, 0.3, 0.3)),
    "field_cap": ((2, 1), (0.7, -1, 0.35), (0.33, 0.35, 0.29), _K, (0.38, 0.4, 0.36)),
    "officer_cap": ((2, 2), (0.6, -1, 0.35), (0.33, 0.35, 0.29), (0.13, 0.17, 0.13), (0.75, 0.76, 0.78)),
    "field_tunic": ((3, 3), (0.2, -1, 0.15), (0.33, 0.35, 0.29), (0.13, 0.17, 0.13), (0.38, 0.4, 0.36)),
    "greatcoat": ((3, 4), (0.2, -1, 0.1), (0.33, 0.35, 0.29), (0.13, 0.17, 0.13), (0.38, 0.4, 0.36)),
    "field_trousers": ((2, 3), (0.2, -1, 0.1), (0.33, 0.35, 0.29), _K, (0.38, 0.4, 0.36)),
    "jackboots": ((2, 3), (1, -0.5, 0.3), (0.12, 0.12, 0.13), _K, None),
    "k98_belt": ((3, 2), (0.3, -1, 0.4), (0.12, 0.12, 0.13), (0.42, 0.42, 0.36), (0.36, 0.37, 0.37)),
    "mp40_belt": ((3, 2), (0.3, -1, 0.4), (0.33, 0.36, 0.22), (0.08, 0.07, 0.06), (0.36, 0.37, 0.37)),
    "tornister": ((3, 3), (-0.4, 1, 0.3), (0.33, 0.35, 0.29), (0.36, 0.24, 0.15), (0.32, 0.34, 0.3)),
    "sappenpanzer": ((3, 3), (0.35, -1, 0.2), (0.33, 0.35, 0.29), (0.25, 0.15, 0.08), (0.6, 0.6, 0.62)),
    "m1_helmet": ((2, 2), (0.8, -1, 0.3), (0.27, 0.27, 0.18), (0.38, 0.34, 0.22), (0.3, 0.32, 0.26)),
    "garrison_cap": ((2, 1), (0.8, -1, 0.3), (0.33, 0.28, 0.2), _K, None),
    "m41_jacket": ((3, 3), (0.2, -1, 0.15), (0.5, 0.47, 0.33), _K, (0.15, 0.15, 0.12)),
    "leggings": ((2, 2), (1, -0.5, 0.3), (0.36, 0.24, 0.15), (0.55, 0.5, 0.36), (0.15, 0.15, 0.14)),
    "cartridge_belt": ((3, 2), (0.3, -1, 0.4), (0.27, 0.27, 0.18), (0.36, 0.36, 0.24), (0.2, 0.2, 0.18)),
    "musette_bag": ((3, 3), (-0.4, 1, 0.3), (0.27, 0.27, 0.18), (0.3, 0.3, 0.2), (0.22, 0.22, 0.2)),
    "flak_vest": ((3, 3), (0.3, -1, 0.15), (0.27, 0.27, 0.18), (0.6, 0.1, 0.08), (0.22, 0.22, 0.2)),
    "binoculars": ((2, 1), (0.4, -1, 0.3), (0.12, 0.12, 0.13), (0.3, 0.18, 0.1), (0.3, 0.35, 0.4)),
    "fedora": ((2, 2), (0.6, -1, 0.35), (0.3, 0.3, 0.32), _K, None),
    "flat_cap": ((2, 1), (0.6, -1, 0.4), (0.42, 0.33, 0.23), _K, None),
    "suit_jacket": ((3, 3), (0.2, -1, 0.15), (0.26, 0.27, 0.33), _W, _K),
    "suit_pants": ((2, 3), (0.2, -1, 0.1), (0.26, 0.27, 0.33), _K, None),
    "waistcoat": ((2, 2), (0.15, -1, 0.15), (0.4, 0.08, 0.12), (0.16, 0.16, 0.18), _GO),
    "overcoat": ((3, 4), (0.2, -1, 0.1), (0.62, 0.45, 0.26), _K, _K),
    "necktie": ((1, 2), (0.0, -1, 0.05), (0.55, 0.12, 0.1), _W, None),
    "shoulder_holster": ((2, 2), (0.4, -1, 0.2), (0.4, 0.26, 0.16), (0.13, 0.08, 0.05), _BR),
    "spats": ((2, 2), (1, -0.6, 0.35), (0.1, 0.1, 0.11), _W, _K),
    "violin_case": ((5, 2), "violin", (0.3, 0.19, 0.12), (0.1, 0.07, 0.05), _BR),
    "bulletproof_vest": ((3, 3), (0.3, -1, 0.15), (0.62, 0.53, 0.38), (0.3, 0.19, 0.11), _ST),
    "outlaw_hat": ((3, 2), (0.5, -1, 0.35), (0.13, 0.13, 0.14), (0.25, 0.16, 0.1), _ST),
    "western_shirt": ((2, 2), (0.1, -1, 0.15), (0.55, 0.12, 0.1), (0.13, 0.13, 0.15), _W),
    "leather_vest": ((2, 2), (0.2, -1, 0.15), _SADDLE, (0.72, 0.6, 0.4), _ST),
    "duster": ((3, 4), (0.2, -1, 0.1), (0.6, 0.5, 0.36), (0.27, 0.18, 0.12), _K),
    "poncho": ((3, 3), (0.25, -1, 0.2), (0.45, 0.3, 0.18), (0.74, 0.66, 0.5), None),
    "chaps": ((2, 3), (0.3, -1, 0.1), _SADDLE, (0.24, 0.31, 0.46), _ST),
    "gun_belt": ((3, 2), (0.3, -1, 0.5), _SADDLE, (0.5, 0.33, 0.2), _BR),
    "bandolier": ((2, 2), (0.0, -1, 0.1), _SADDLE, (0.6, 0.09, 0.08), _BR),
    "neckerchief": ((1, 1), (0.1, -1, 0.3), (0.6, 0.12, 0.1), _W, None),
    "spurred_boots": ((2, 3), (1, -0.5, 0.3), _SADDLE, (0.72, 0.58, 0.38), _ST),
    "saddlebags": ((4, 3), (-0.3, 1, 0.25), _SADDLE, (0.55, 0.47, 0.36), _BR),
    "iron_breastplate": ((3, 3), (0.35, -1, 0.2), (0.42, 0.42, 0.45), (0.36, 0.22, 0.13), _ST),
    "ninja_hood": ((2, 2), (0.4, -1, 0.15), _INK, (0.45, 0.08, 0.08), None),
    "ninja_mask": ((1, 1), (0.3, -1, 0.1), _INK, _K, None),
    "war_mask": ((2, 2), (0.5, -1, 0.1), (0.5, 0.06, 0.06), (0.09, 0.08, 0.08), (0.9, 0.82, 0.6)),
    "ninja_jacket": ((2, 3), (0.1, -1, 0.1), _INK, (0.05, 0.05, 0.055), (0.3, 0.3, 0.33)),
    "ninja_pants": ((2, 3), (0.2, -1, 0.1), _INK, (0.2, 0.2, 0.21), None),
    "tabi": ((2, 2), (0.8, -1, 0.45), _INK, _K, None),
    "arm_wraps": ((1, 1), (0.2, -0.4, 1), (0.3, 0.3, 0.32), (0.12, 0.12, 0.13), _ST),
    "utility_sash": ((3, 1), (0.1, -1, 0.15), (0.42, 0.1, 0.12), (0.14, 0.13, 0.13), _ST),
    "ninja_sword": ((2, 5), "sword", (0.12, 0.11, 0.12), (0.4, 0.09, 0.09), (0.55, 0.53, 0.5)),
    "lacquered_cuirass": ((3, 3), (0.3, -1, 0.15), (0.12, 0.11, 0.12), (0.6, 0.1, 0.09), _GO),
    "football_helmet": ((2, 2), (0.9, -1, 0.25), (0.62, 0.08, 0.09), _W, (0.78, 0.79, 0.82)),
    "football_jersey": ((2, 2), (0.1, -1, 0.15), (0.62, 0.08, 0.09), _W, None),
    "football_pants": ((2, 3), (0.5, -1, 0.1), (0.86, 0.86, 0.84), (0.62, 0.08, 0.09), _W),
    "cleats": ((2, 2), (1, -0.6, 0.35), (0.88, 0.88, 0.86), (0.62, 0.08, 0.09), _ST),
    "receiver_gloves": ((1, 1), (0.1, -0.3, 1), (0.62, 0.08, 0.09), _W, None),
    "eye_black": ((1, 1), (0.0, -1, 0.05), (0.16, 0.16, 0.17), (0.2, 0.2, 0.2), None),
    "hand_warmer": ((2, 2), (0.25, -1, 0.35), (0.62, 0.08, 0.09), (0.14, 0.14, 0.15), _W),
    "shoulder_pads": ((3, 3), (0.35, -1, 0.35), (0.86, 0.86, 0.84), (0.62, 0.08, 0.09), (0.14, 0.14, 0.15)),
    "varsity_jacket": ((3, 3), (0.15, -1, 0.15), (0.62, 0.08, 0.09), (0.86, 0.81, 0.68), (0.9, 0.88, 0.8)),
    "team_duffel": ((5, 3), (-0.1, 1, 0.3), (0.62, 0.08, 0.09), (0.38, 0.19, 0.1), _W),
    "tricorn": ((3, 2), (0.4, -1, 0.35), (0.2, 0.2, 0.21), (0.85, 0.8, 0.68), (0.72, 0.6, 0.35)),
    "captain_hat": ((3, 2), (0.3, -1, 0.3), (0.16, 0.16, 0.17), (0.9, 0.89, 0.84), _GO),
    "head_scarf": ((1, 1), (0.7, -1, 0.3), (0.62, 0.08, 0.09), _W, None),
    "eyepatch": ((1, 1), (-0.3, -1, 0.15), (0.2, 0.2, 0.21), _K, None),
    "pirate_shirt": ((2, 2), (0.1, -1, 0.15), (0.85, 0.8, 0.68), (0.8, 0.76, 0.66), (0.5, 0.4, 0.26)),
    "sailor_vest": ((2, 2), (0.2, -1, 0.15), (0.2, 0.25, 0.42), (0.72, 0.6, 0.38), _BR),
    "sea_coat": ((3, 4), (0.2, -1, 0.1), (0.42, 0.09, 0.13), (0.72, 0.65, 0.5), _GO),
    "breeches": ((2, 2), (0.3, -1, 0.1), (0.62, 0.53, 0.38), _K, None),
    "bucket_boots": ((2, 3), (1, -0.6, 0.3), (0.36, 0.24, 0.15), (0.5, 0.34, 0.2), _BR),
    "buckle_shoes": ((2, 2), (0.9, -1, 0.45), (0.16, 0.16, 0.17), (0.85, 0.83, 0.76), _BR),
    "pirate_sash": ((2, 2), (0.2, -1, 0.3), (0.62, 0.08, 0.09), (0.34, 0.2, 0.12), _BR),
    "cutlass_baldric": ((2, 3), (0.9, -1, 0.1), _SADDLE, (0.14, 0.13, 0.13), _BR),
    "parrot": ((1, 2), (0.5, -1, 0.15), (0.65, 0.09, 0.09), (0.14, 0.32, 0.68), (0.92, 0.88, 0.72)),
    "treasure_chest": ((4, 3), (-0.35, 1, 0.45), (0.38, 0.25, 0.16), (0.9, 0.68, 0.22), (0.38, 0.37, 0.36)),
    "boarding_cuirass": ((3, 3), (0.35, -1, 0.2), (0.6, 0.61, 0.64), (0.34, 0.2, 0.12), _GO),
    "skull_balaclava": ((1, 1), (0.25, -1, 0.05), (0.15, 0.15, 0.16), (0.88, 0.86, 0.79), None),
    "aviators": ((1, 1), (0.35, -1, 0.15), (0.11, 0.11, 0.12), _K, _GO),
    "silk_shirt": ((2, 2), (0.1, -1, 0.15), (0.13, 0.12, 0.12), (0.8, 0.57, 0.16), _GO),
    "gold_chain": ((1, 1), (0.0, -1, 0.25), (0.86, 0.62, 0.14), _K, _GO),
    "comms_headset": ((2, 2), (0.6, -1, 0.15), (0.17, 0.17, 0.18), (0.26, 0.26, 0.27), None),
    "assault_carrier": ((3, 4), (0.3, -1, 0.15), (0.5, 0.4, 0.27), (0.17, 0.17, 0.18), (0.2, 0.2, 0.21)),
    "concealed_vest": ((2, 3), (0.3, -1, 0.15), (0.17, 0.17, 0.18), (0.26, 0.26, 0.27), None),
    "thigh_rig": ((3, 2), (0.3, -1, 0.2), (0.5, 0.4, 0.27), (0.15, 0.15, 0.16), (0.27, 0.27, 0.28)),
    "trophy_belt": ((2, 1), (0.1, -1, 0.3), _SADDLE, (0.72, 0.6, 0.4), _GO),
    "ostrich_boots": ((2, 2), (1, -0.6, 0.3), (0.62, 0.53, 0.38), (0.26, 0.17, 0.11), _GO),
    "money_bag": ((5, 3), (-0.1, 1, 0.55), (0.18, 0.18, 0.19), (0.52, 0.63, 0.44), (0.85, 0.78, 0.55)),
}
PAIRS = ("spats", "spurred_boots", "tabi", "arm_wraps", "cleats", "receiver_gloves", "bucket_boots", "buckle_shoes", "ostrich_boots", "jackboots", "leggings")   # one's enough
STRAPS = {"team_duffel": 0.1, "money_bag": 0.1, "treasure_chest": 0.1, "tornister": 0.1, "musette_bag": 0.1}      # leave off what's further forward than this (y)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 12
    sc.cycles.device = "CPU"
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (1, 1, 1, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(40), math.radians(-20), math.radians(30))
    sc.collection.objects.link(sun)
    return sc


def tint(ob, color, tex_path, accent=(0.07, 0.07, 0.07), trim=None):
    m = bpy.data.materials.new("icon")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.8
    if tex_path and os.path.exists(tex_path):
        ti = nt.nodes.new("ShaderNodeTexImage")
        ti.image = bpy.data.images.load(tex_path)
        ti.image.colorspace_settings.name = "Non-Color"
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(ti.outputs["Color"], sep.inputs[0])
        mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
        mul.inputs["Factor"].default_value = 1.0
        mul.inputs[6].default_value = (*color, 1)
        nt.links.new(sep.outputs[0], mul.inputs[7])
        acc = nt.nodes.new("ShaderNodeMix"); acc.data_type = "RGBA"
        nt.links.new(sep.outputs[1], acc.inputs["Factor"])
        nt.links.new(mul.outputs[2], acc.inputs[6])
        acc.inputs[7].default_value = (*accent, 1)
        last = acc
        if trim:
            tr = nt.nodes.new("ShaderNodeMix"); tr.data_type = "RGBA"
            nt.links.new(sep.outputs[2], tr.inputs["Factor"])
            nt.links.new(acc.outputs[2], tr.inputs[6])
            tr.inputs[7].default_value = (*trim, 1)
            last = tr
        nt.links.new(last.outputs[2], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*color, 1)
    ob.data.materials.clear()
    ob.data.materials.append(m)


def frame_and_render(sc, objs, view, footprint, path):
    for o in objs:
        o.data.update()
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    centre = (lo + hi) / 2
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    d = Vector(view).normalized()
    cam.location = centre + d * 5.0
    cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
    # Fit: project the box corners onto the camera plane.
    inv = cam.matrix_world.inverted()
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted()
    local = [inv @ p for p in pts]
    wx = max(p.x for p in local) - min(p.x for p in local)
    wy = max(p.y for p in local) - min(p.y for p in local)
    aspect = footprint[0] / footprint[1]
    sc.render.resolution_x = footprint[0] * CELL
    sc.render.resolution_y = footprint[1] * CELL
    cam.data.sensor_fit = "AUTO"
    cam.data.ortho_scale = max(wx, wy * aspect) * 1.12 if aspect >= 1 else max(wy, wx / aspect) * 1.12
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("icon", os.path.basename(path))


def gear_icon(gid):
    """One gear item's icon, rendered from its glb."""
    fp, view, color, half = GEAR[gid]
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "gear", gid, gid + ".glb"))
    for o in [o for o in sc.objects if o.type == "MESH" and o.name.startswith("Icosphere")]:
        bpy.data.objects.remove(o)  # the importer's bone-display shape
    meshes = [o for o in sc.objects if o.type == "MESH"]
    for o in meshes:
        o.modifiers.clear()
        o.parent = None
        if half:
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.x < 0], context="VERTS")
            bm.to_mesh(o.data)
            bm.free()
        tint(o, color, os.path.join(ROOT, "assets", "gear", gid, gid + "_detail.png"))
    for o in [o for o in sc.objects if o.type == "ARMATURE"]:
        bpy.data.objects.remove(o)
    frame_and_render(sc, meshes, view, fp, os.path.join(OUT, gid + ".png"))


def print_silk(ob, base, gilt):
    """The cloth shader's pattern 8 (mirrored scrolls), as vertex colours."""
    at = ob.data.color_attributes.new("silk", "FLOAT_COLOR", "POINT")
    for i, v in enumerate(ob.data.vertices):
        x, y = abs(v.co.x) * 1.15 * 25.0, (v.co.z + abs(v.co.y) * 0.25) * 25.0
        for k in range(3):
            x, y = x + 0.62 * math.sin(y * 1.35 + 1.3 * (k + 1)), y + 0.62 * math.sin(x * 1.35 + 2.1 * (k + 1))
        q = abs(math.sin(x) * math.cos(y))
        at.data[i].color = (*(gilt if abs(q - 0.42) < 0.12 or q > 0.86 else base), 1)
    nt = ob.data.materials[0].node_tree
    mul = next(n for n in nt.nodes if n.type == "MIX" and n.blend_type == "MULTIPLY")
    a = nt.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "silk"
    nt.links.new(a.outputs[0], mul.inputs[6])


def faction_icon(gid):
    """A piece of the factions' gear, from its glb. One boot, shoe or arm wrap of a pair is
    enough; the violin case and the sword are laid along their tiles (straps left off)."""
    fp, view, color, accent, trim = FACTION_GEAR[gid]
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "gear", gid, gid + ".glb"))
    for o in [o for o in sc.objects if o.type == "MESH" and o.name.startswith("Icosphere")]:
        bpy.data.objects.remove(o)
    meshes = [o for o in sc.objects if o.type == "MESH"]
    for o in meshes:
        o.modifiers.clear()
        o.parent = None
        bm = bmesh.new()
        bm.from_mesh(o.data)
        if gid in PAIRS:
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.x < 0], context="VERTS")
        if view in ("violin", "sword") or gid in STRAPS:
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < STRAPS.get(gid, 0.17) or (gid in STRAPS and v.co.z > 1.43)], context="VERTS")
            bits, seen = [], set()                                          # (and any scrap of strap that leaves)
            for v0 in bm.verts:
                if v0 in seen:
                    continue
                part, todo = {v0}, [v0]
                while todo:
                    for e in todo.pop().link_edges:
                        for v in e.verts:
                            if v not in part:
                                part.add(v)
                                todo.append(v)
                seen |= part
                if gid in STRAPS and min(v.co.z for v in part) > (1.33 if gid == "treasure_chest" else 1.395):
                    bits += part
            bmesh.ops.delete(bm, geom=bits, context="VERTS")
        if gid == "silk_shirt":
            bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=7, use_grid_fill=True)
        if view == "sword":      # (not the bundle either)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        if view in ("violin", "sword"):
            from mathutils import Matrix
            deg = {"violin": 24 + 90, "sword": -33 - 0}[view]
            bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 1.27), matrix=Matrix.Rotation(math.radians(deg if view == "violin" else -deg), 3, "Y"))
        bm.to_mesh(o.data)
        bm.free()
        tint(o, color, os.path.join(ROOT, "assets", "gear", gid, gid + "_detail.png"), accent, trim)
        if gid == "silk_shirt":
            print_silk(o, color, accent)
    for o in [o for o in sc.objects if o.type == "ARMATURE"]:
        bpy.data.objects.remove(o)
    frame_and_render(sc, meshes, (0, 1, 0.1) if isinstance(view, str) else view, fp, os.path.join(OUT, gid + ".png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    for gid in FACTION_GEAR:
        faction_icon(gid)
    for gid, (fp, view, color, half) in GEAR.items():
        gear_icon(gid)

    # Magazine: the Magazine part of the 1911.
    sc = reset()
    with bpy.data.libraries.load(os.path.join(ROOT, "assets", "weapons", "m1911", "m1911.blend")) as (src, dst):
        dst.objects = ["Magazine"]
    mag = dst.objects[0]
    sc.collection.objects.link(mag)
    mag.parent = None
    frame_and_render(sc, [mag], (1, 0.15, 0.1), (1, 1), os.path.join(OUT, "mag_1911.png"))


def weapons():
    """The whole 1911 from the right side (2x1) and the Ka-Bar laid flat (3x1)."""
    for wid, blend, fp, rot_x in [("m1911", "m1911/m1911.blend", (2, 1), 0.0), ("kabar", "kabar/kabar.blend", (3, 1), -72.0)]:
        sc = reset()
        with bpy.data.libraries.load(os.path.join(ROOT, "assets", "weapons", blend)) as (src, dst):
            dst.objects = list(src.objects)
        meshes = []
        for o in dst.objects:
            if o is None:
                continue
            sc.collection.objects.link(o)
            if o.type == "MESH":
                meshes.append(o)
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        if rot_x != 0.0:
            from mathutils import Matrix
            r = Matrix.Rotation(math.radians(rot_x), 4, "X")
            for o in meshes:
                o.matrix_world = r @ o.matrix_world
        frame_and_render(sc, meshes, (1, 0.0, 0.08), fp, os.path.join(OUT, wid + ".png"))


PARTS = {  # id: footprint, view direction
    "barrel_1911_threaded": ((2, 1), (1, 0.0, 0.15)),
    "supp_45": ((2, 1), (1, 0.0, 0.15)),
    "grips_1911_rubber": ((1, 1), (1, 0.0, 0.1)),
    "sights_1911_night": ((1, 1), (0.6, -1.0, 0.5)),
    "rail_1911": ((1, 1), (1, 0.3, -0.4)),
    "light_m3": ((1, 1), (1, 0.4, 0.2)),
}
M4PARTS = {  # m4_parts_build.py
    "handguard_m4_std": ((3, 1), (1, 0.15, 0.35)),
    "handguard_m4_mlok": ((3, 1), (1, 0.15, 0.25)),
    "fh_3prong": ((1, 1), (1, 0.6, 0.4)),
    "brake_556": ((1, 1), (1, 0.6, 0.4)),
    "supp_556": ((2, 1), (1, 0.1, 0.2)),
}
M500PARTS = {  # m500_parts_build.py
    "barrel_m500_20": ((5, 1), (1, 0.05, 0.15)),
    "heat_shield_m500": ((3, 1), (1, 0.1, 0.5)),
    "stock_m500_pg": ((3, 2), (1, 0.0, 0.1)),
    "forend_m500_light": ((2, 1), (1, 0.5, 0.3)),
    "saddle_m500": ((2, 1), (-1, 0.1, 0.25)),
}
MP5PARTS = {  # mp5_parts_build.py
    "supp_mp5": ((2, 1), (1, 0.15, 0.15)),
    "stock_mp5_a3": ((2, 1), (1, 0.15, 0.2)),
    "claw_mp5": ((2, 1), (1, 0.4, 0.4)),
    "handguard_mp5_light": ((2, 1), (1, 0.5, 0.2)),
}
MAC10PARTS = {  # mac10_parts_build.py
    "supp_mac10": ((2, 1), (1, 0.15, 0.15)),
    "strap_mac10": ((1, 1), (1, 0.3, 0.2)),
    "rail_mac10": ((1, 1), (1, 0.4, 0.4)),
}
AKPARTS = {  # akm_parts_build.py
    "supp_762": ((2, 1), (1, 0.15, 0.15)),
    "mount_ak": ((2, 1), (-1, 0.4, 0.4)),
}
UMPPARTS = {  # ump45_parts_build.py
    "supp_ump45": ((2, 1), (1, 0.15, 0.15)),
    "vfg": ((1, 1), (1, 0.3, 0.2)),
}
GLOCKPARTS = {  # glock30_parts_build.py, optics_build.py
    "barrel_g30_threaded": ((2, 1), (1, 0.3, 0.2)),
    "plate_g30_rmr": ((1, 1), (1, 0.3, 0.6)),
    "rds_pistol": ((1, 1), (1, -0.45, 0.3)),
}
OPTICS = {  # optics_build.py
    "rds_micro": ((1, 1), (1, -0.45, 0.3)),
    "holo": ((2, 1), (1, -0.35, 0.25)),
    "prism_4x": ((2, 1), (1, -0.2, 0.2)),
    "buis_rear": ((1, 1), (1, -0.6, 0.3)),
    "scope_mildot": ((3, 1), (1, -0.25, 0.18)),
}


def parts(table=None):
    for pid, (fp, view) in (table or PARTS).items():
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "parts", pid + ".glb"))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        if pid.startswith("grips_1911"):   # one panel is enough for the icon: drop the left side's
            for o in list(meshes):
                if o.type == "MESH":
                    bm = bmesh.new()
                    bm.from_mesh(o.data)
                    bmesh.ops.delete(bm, geom=[v for v in bm.verts if (o.matrix_world @ v.co).x < -0.001], context="VERTS")
                    bm.to_mesh(o.data)
                    bm.free()
            meshes = [o for o in sc.objects if o.type == "MESH" and len(o.data.vertices)]
        if pid.startswith("sights_1911"):   # the rear sight brought up next to the front one
            for o in meshes:
                for v in o.data.vertices:
                    w = o.matrix_world @ v.co
                    if w.y < 0.0:
                        v.co = o.matrix_world.inverted() @ (w + Vector((0.0, 0.150, 0.0)))
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, pid + ".png"))
    if table:
        return
    # Stock parts use the whole-gun picture's look: simple stand-ins.
    import shutil
    shutil.copy(os.path.join(OUT, "barrel_1911_threaded.png"), os.path.join(OUT, "barrel_1911_gi.png"))


def m4():
    """The M4A1 (5x2), its STANAG magazine (1x2) and its built-in furniture, from m4a1.blend (m4_import.py)."""
    def load(names):
        sc = reset()
        with bpy.data.libraries.load(os.path.join(ROOT, "assets", "weapons", "m4a1", "m4a1.blend")) as (src, dst):
            dst.objects = [n for n in src.objects if names is None or n in names]
        meshes = []
        for o in dst.objects:
            if o is None:
                continue
            sc.collection.objects.link(o)
            if o.type == "MESH":
                meshes.append(o)
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        return sc, meshes
    sc, meshes = load(None)
    frame_and_render(sc, meshes, (1, 0.0, 0.06), (5, 2), os.path.join(OUT, "m4a1.png"))
    for name, out, fp, view in [("Magazine", "mag_stanag", (1, 2), (1, 0.1, 0.05)),
                                ("Handguard", "rail_m4_quad", (3, 1), (1, 0.2, 0.3)),
                                ("buttstock", "stock_m4_6pos", (2, 1), (1, 0.1, 0.1)),
                                ("RearSight", "carry_m4", (2, 1), (1, -0.3, 0.3)),
                                ("flash_hider", "fh_a2", (1, 1), (1, 0.3, 0.2))]:
        sc, meshes = load([name])
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def m500():
    """The Mossberg 500 from the right side (6x2), from m500.blend (m500_build.py)."""
    sc = reset()
    with bpy.data.libraries.load(os.path.join(ROOT, "assets", "weapons", "m500", "m500.blend")) as (src, dst):
        dst.objects = list(src.objects)
    meshes = []
    for o in dst.objects:
        if o is None:
            continue
        sc.collection.objects.link(o)
        if o.type == "MESH":
            meshes.append(o)
    frame_and_render(sc, meshes, (1, 0.0, 0.06), (6, 2), os.path.join(OUT, "m500.png"))


def mp5():
    """The MP5A4 from the right side (4x2), its magazine (1x2), and its built-in handguard
    and fixed stock (the default parts), from mp5_build.py's glbs."""
    for glb, out, fp, view, only in [("mp5.glb", "mp5a4", (4, 2), (1, 0.0, 0.06), None),
                                     ("mp5_mag.glb", "mag_mp5", (1, 2), (1, 0.1, 0.05), None),
                                     ("mp5.glb", "handguard_mp5_slim", (2, 1), (1, 0.5, 0.2), "Handguard"),
                                     ("mp5.glb", "stock_mp5_a2", (2, 2), (1, 0.1, 0.1), "Stock")]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "mp5", glb))
        if only:
            for o in [o for o in sc.objects if o.type == "MESH" and o.name != only]:
                bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def mac10():
    """The MAC-10 from the right side, stock folded (2x2), its magazine (1x2) and the wire
    stock (pulled out, 2x1), from mac10_build.py's glbs."""
    for glb, out, fp, view, drop in [("mac10.glb", "mac10", (2, 2), (1, 0.0, 0.06), ["StockOut"]),
                                     ("mac10_mag.glb", "mag_mac10", (1, 2), (1, 0.1, 0.05), []),
                                     ("mac10.glb", "stock_mac10", (2, 1), (1, 0.2, 0.2), None)]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "mac10", glb))
        for o in [o for o in sc.objects if o.type == "MESH" and (o.name in drop if drop is not None else o.name != "StockOut")]:
            bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def ump45():
    """The UMP45 from the right side, stock folded (3x2), its magazine (1x2) and the stock
    (out, 2x1), from ump45_build.py's glbs."""
    for glb, out, fp, view, drop in [("ump45.glb", "ump45", (3, 2), (1, 0.0, 0.06), ["StockOut"]),
                                     ("ump45_mag.glb", "mag_ump45", (1, 2), (1, 0.1, 0.05), []),
                                     ("ump45.glb", "stock_ump", (2, 1), (1, 0.2, 0.2), None)]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "ump45", glb))
        for o in [o for o in sc.objects if o.type == "MESH" and (o.name in drop if drop is not None else o.name != "StockOut")]:
            bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def mp40():
    """The MP40 from the right side, stock folded (4x2), its magazine (1x2) and the stock
    (out, 2x1), from mp40_build.py's glbs."""
    for glb, out, fp, view, drop in [("mp40.glb", "mp40", (4, 2), (1, 0.0, 0.06), ["StockOut"]),
                                     ("mp40_mag.glb", "mag_mp40", (1, 2), (1, 0.1, 0.05), []),
                                     ("mp40.glb", "stock_mp40", (2, 1), (1, 0.2, 0.2), None)]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "mp40", glb))
        for o in [o for o in sc.objects if o.type == "MESH" and (o.name in drop if drop is not None else o.name != "StockOut")]:
            bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def marlin():
    """The Marlin 1894 from the right side (6x2), from marlin_build.py's glb."""
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "marlin", "marlin.glb"))
    meshes = [o for o in sc.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    frame_and_render(sc, meshes, (1, 0.0, 0.05), (6, 2), os.path.join(OUT, "marlin1894.png"))


def aug():
    """The Steyr AUG from the right side (5x2) and its two magazines, from aug_import.py's glbs."""
    for glb, out, fp, view in [("aug.glb", "aug_a1", (5, 2), (1, 0.0, 0.05)),
                               ("aug_mag.glb", "mag_aug", (1, 2), (1, 0.1, 0.05)),
                               ("aug_mag42.glb", "mag_aug_42", (1, 3), (1, 0.1, 0.05))]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "aug", glb))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))
    # The built-in scope (scope_aug): the receiver's tube and its glass, cut off above the mounts.
    import bmesh
    import json
    with open(os.path.join(ROOT, "assets", "weapons", "aug", "aug_dims.json")) as fh:
        cut_z = json.load(fh)["scope_axis_z"] - 0.016
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "aug", "aug.glb"))
    bpy.context.view_layer.update()
    keep = []
    for o in [o for o in sc.objects if o.type == "MESH"]:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
        if o.name.split(".")[0] not in ("Receiver", "Ocular", "Lens"):
            bpy.data.objects.remove(o, do_unlink=True)
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        # glTF is Y-up: the scope's height is world Z after import.
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if (mw @ v.co).z < cut_z], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
        keep.append(o)
    frame_and_render(sc, keep, (1, 0.0, 0.1), (2, 1), os.path.join(OUT, "scope_aug.png"))


def garand():
    """The M1 Garand from the right side (6x2), a loaded en-bloc clip (1x1), from garand_build.py's glbs."""
    for glb, out, fp, view in [("garand.glb", "garand", (6, 2), (1, 0.0, 0.05)),
                               ("garand_clip.glb", "clip_garand", (1, 1), (1, 0.35, 0.3))]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "garand", glb))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def k98():
    """The Kar98k from the right side (6x2), from k98_build.py's glb."""
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "k98", "k98.glb"))
    meshes = [o for o in sc.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    frame_and_render(sc, meshes, (1, 0.0, 0.05), (6, 2), os.path.join(OUT, "k98k.png"))


def stg44():
    """The StG 44 from the right side (5x2) and its 30-round magazine (1x2), from stg44_build.py's glbs."""
    for glb, out, fp, view in [("stg44.glb", "stg44", (5, 2), (1, 0.0, 0.05)),
                               ("stg44_mag.glb", "mag_stg44", (1, 2), (1, 0.1, 0.05))]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "stg44", glb))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def saiga():
    """The Saiga-12K from the right side, stock folded (4x2), its magazine (1x2) and the
    stock (out, 2x1), from saiga_build.py's glbs."""
    for glb, out, fp, view, drop in [("saiga.glb", "saiga12k", (4, 2), (1, 0.0, 0.06), ["StockOut"]),
                                     ("saiga_mag.glb", "mag_saiga", (1, 2), (1, 0.1, 0.05), []),
                                     ("saiga.glb", "stock_saiga", (2, 1), (1, 0.2, 0.2), None)]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "saiga", glb))
        for o in [o for o in sc.objects if o.type == "MESH" and (o.name in drop if drop is not None else o.name != "StockOut")]:
            bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def scar():
    """The FN SCAR-L from the right side, stock folded (4x2), its stock (out, 2x1) and its
    flash hider (1x1), from scar_build.py's glbs."""
    for glb, out, fp, view, keep in [("scar/scar.glb", "scar_l", (4, 2), (1, 0.0, 0.06), lambda n: n != "StockOut"),
                                     ("scar/scar.glb", "stock_scar", (2, 1), (1, 0.2, 0.2), lambda n: n == "StockOut"),
                                     ("parts/fh_scar.glb", "fh_scar", (1, 1), (1, 0.6, 0.4), lambda n: True)]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", glb))
        bpy.context.view_layer.update()
        for o in [o for o in sc.objects if o.type == "MESH"]:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        for o in [o for o in sc.objects if o.type == "MESH" and not keep(o.name)]:
            bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def m14():
    """The M14 from the right side (6x2) and its two magazines, from m14_build.py's glbs."""
    for glb, out, fp, view in [("m14.glb", "m14", (6, 2), (1, 0.0, 0.05)),
                               ("m14_mag.glb", "mag_m14", (1, 2), (1, 0.1, 0.05)),
                               ("m14_mag10.glb", "mag_m14_10", (1, 1), (1, 0.1, 0.05))]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "m14", glb))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def ppsh():
    """The PPSh-41 from the right side with its drum (5x2), the drum (2x2) and the 35-round
    box (1x2), from ppsh_build.py's glbs."""
    for glb, out, fp, view, drop in [("ppsh.glb", "ppsh41", (5, 2), (1, 0.0, 0.06), ("MagStick",)),
                                     ("ppsh_drum.glb", "mag_ppsh_71", (2, 2), (1, 0.25, 0.1), ()),
                                     ("ppsh_stick.glb", "mag_ppsh_35", (1, 2), (1, 0.1, 0.05), ())]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "ppsh", glb))
        bpy.context.view_layer.update()
        for o in [o for o in sc.objects if o.type == "MESH"]:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        for o in [o for o in sc.objects if o.type == "MESH" and o.name in drop]:
            bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def fal():
    """The FN FAL from the right side (6x2), its magazine (1x2) and its flash hider (1x1),
    from fal_build.py's glbs."""
    for glb, out, fp, view in [("fal/fal.glb", "fal", (6, 2), (1, 0.0, 0.05)),
                               ("fal/fal_mag.glb", "mag_fal", (1, 2), (1, 0.1, 0.05)),
                               ("parts/fh_fal.glb", "fh_fal", (1, 1), (1, 0.6, 0.4))]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", glb))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def thompson():
    """The Thompson from the right side (5x2) and its two magazines (1x2), from
    thompson_build.py's glbs."""
    for glb, out, fp, view in [("thompson.glb", "thompson", (5, 2), (1, 0.0, 0.05)),
                               ("thompson_mag.glb", "mag_thompson", (1, 2), (1, 0.1, 0.05)),
                               ("thompson_mag20.glb", "mag_thompson_20", (1, 2), (1, 0.1, 0.05))]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "thompson", glb))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


# The movie classics and modern oddballs (fun_kit.py and their own builders): folder, then
# (glb, icon, footprint, view, what to leave out, what to keep only, lay it on its end).
FUN = {
    "deagle": [("deagle.glb", "deagle", (3, 2), (1, 0.0, 0.06), [], None, False), ("deagle_mag.glb", "mag_deagle", (1, 1), (1, 0.1, 0.05), [], None, False)],
    "m29": [("m29.glb", "m29", (3, 2), (1, 0.0, 0.06), [], None, False), ("speedloader_44.glb", "speedloader_44", (1, 1), (1, 0.6, 0.4), [], None, False)],
    "uzi": [("uzi.glb", "uzi", (3, 2), (1, 0.0, 0.06), ["StockOut"], None, False), ("uzi_mag.glb", "mag_uzi", (1, 2), (1, 0.1, 0.05), [], None, False),
            ("uzi.glb", "stock_uzi", (2, 1), (1, 0.2, 0.2), [], "StockOut", False)],
    "tec9": [("tec9.glb", "tec9", (3, 2), (1, 0.0, 0.06), [], None, False), ("tec9_mag.glb", "mag_tec9", (1, 2), (1, 0.1, 0.05), [], None, False)],
    "mp7": [("mp7.glb", "mp7", (3, 2), (1, 0.0, 0.06), ["StockOut"], None, False), ("mp7_mag.glb", "mag_mp7", (1, 2), (1, 0.1, 0.05), [], None, False),
            ("mp7.glb", "stock_mp7", (2, 1), (1, 0.2, 0.2), [], "StockOut", False)],
    "vector": [("vector.glb", "vector", (3, 2), (-1, 0.0, 0.06), ["StockOut", "Mag13"], None, False),
               ("mag_g21_25.glb", "mag_g21_25", (1, 2), (1, 0.1, 0.05), [], None, False),
               ("vector.glb", "stock_vector", (2, 1), (1, 0.2, 0.2), [], "StockOut", False)],
    "p90": [("p90.glb", "p90", (4, 2), (1, 0.0, 0.06), [], None, False), ("p90_mag.glb", "mag_p90", (1, 2), (1, 0.15, 0.0), [], None, True),
            ("p90.glb", "sight_p90", (2, 1), (1, 0.2, 0.2), [], "Optic", False)],
    "famas": [("famas.glb", "famas", (5, 2), (1, 0.0, 0.05), [], None, False), ("famas_mag.glb", "mag_famas", (1, 2), (1, 0.1, 0.05), [], None, False)],
    "m60": [("m60.glb", "m60", (6, 2), (-1, 0.0, 0.05), [], None, False), ("m60_belt.glb", "belt_m60", (2, 1), (-1, 0.1, 0.1), [], None, False)],
    "spas12": [("spas12.glb", "spas12", (5, 2), (1, 0.0, 0.05), ["StockOut"], None, False),
               ("spas12.glb", "stock_spas", (2, 1), (1, 0.2, 0.2), [], "StockOut", False)],
    "sawedoff": [("sawedoff.glb", "sawedoff", (3, 1), (1, 0.0, 0.05), [], None, False)],
}


def fun_guns(only=None):
    """The eleven newer guns from the side (the Vector and the M60 from the left, where the
    folded stock and the bandolier aren't in the way), their magazines, the Model 29's
    speedloader, the folding stocks (out) and the P90's ring sight."""
    for folder, jobs in FUN.items():
        if only and folder not in only:
            continue
        for glb, out, fp, view, drop, keep, on_end in jobs:
            sc = reset()
            bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", folder, glb))
            bpy.context.view_layer.update()
            for o in [o for o in sc.objects if o.type == "MESH"]:
                mw = o.matrix_world.copy()
                names = []
                q = o
                while q is not None:
                    names.append(q.name)
                    q = q.parent
                o["chain"] = "/".join(names)
                o.parent = None
                o.matrix_world = mw
            for o in [o for o in sc.objects if o.type == "MESH"]:
                chain = o["chain"].split("/")
                gone = any(n.split(".")[0] in drop for n in chain) or (keep is not None and not any(n.split(".")[0] == keep for n in chain))
                if gone:
                    bpy.data.objects.remove(o)
            meshes = [o for o in sc.objects if o.type == "MESH"]
            if on_end:                      # a magazine that lies flat on the gun: stand it up for its 1x2 square
                for o in meshes:
                    o.matrix_world = Matrix.Rotation(math.radians(90.0), 4, "X") @ o.matrix_world
            frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def akm():
    """The AKM from the right side (5x2), its magazine (1x2) and its built-in slant brake,
    from akm_build.py's glbs."""
    for glb, out, fp, view, keep in [("akm.glb", "akm", (5, 2), (1, 0.0, 0.05), None),
                                     ("akm_mag.glb", "mag_akm", (1, 2), (1, 0.1, 0.05), None),
                                     ("akm.glb", "brake_ak", (1, 1), (1, 0.3, 0.2), "Brake")]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "akm", glb))
        if keep:
            for o in [o for o in sc.objects if o.type == "MESH" and o.name != keep]:
                bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def glock30():
    """The Glock 30 from the right side (2x1) with its 10-round magazine, both magazines
    on their own, and its built-in barrel and cover plate, from glock30_build.py's glbs."""
    for glb, out, fp, view, keep in [("glock30.glb", "glock30", (2, 1), (1, 0.0, 0.06), None),
                                     ("mag_g30.glb", "mag_g30", (1, 1), (1, 0.1, 0.05), None),
                                     ("mag_g21.glb", "mag_g21", (1, 2), (1, 0.1, 0.05), None),
                                     ("glock30.glb", "barrel_g30", (1, 1), (1, 0.3, 0.2), "Barrel"),
                                     ("glock30.glb", "cover_g30", (1, 1), (1, 0.3, 0.6), "MosCover")]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "glock30", glb))
        for o in [o for o in sc.objects if o.type == "MESH" and ((keep and o.name != keep) or (not keep and o.name == "Mag13"))]:
            bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def glock18():
    """The Glock 18 from the right side (2x1) with its 19-round magazine, and the three
    magazines on their own, from glock18_build.py's glbs."""
    for glb, out, fp, view, drop in [("glock18.glb", "glock18", (2, 1), (1, 0.0, 0.06), ("Mag17", "Mag33")),
                                     ("mag_g17.glb", "mag_g17", (1, 1), (1, 0.1, 0.05), ()),
                                     ("mag_g17_19.glb", "mag_g17_19", (1, 1), (1, 0.1, 0.05), ()),
                                     ("mag_g17_33.glb", "mag_g17_33", (1, 2), (1, 0.1, 0.05), ())]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "glock18", glb))
        for o in [o for o in sc.objects if o.type == "MESH" and o.name in drop]:
            bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def m1911s():
    """The three 1911s from the right side (2x1), and their own grips and sights."""
    for wid in ("m1911", "m1911_ww1", "m1911_tac"):
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", wid, wid + ".glb"))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, (1, 0.0, 0.08), (2, 1), os.path.join(OUT, wid + ".png"))
    parts({"grips_1911_walnut": ((1, 1), (1, 0.0, 0.1)), "grips_1911_ww1": ((1, 1), (1, 0.0, 0.1)),
           "grips_1911_g10": ((1, 1), (1, 0.0, 0.1)), "grips_1911_rubber": ((1, 1), (1, 0.0, 0.1)),
           "sights_1911_gi": ((1, 1), (0.6, -1.0, 0.5)), "sights_1911_novak": ((1, 1), (0.6, -1.0, 0.5)),
           "sights_1911_night": ((1, 1), (0.6, -1.0, 0.5)), "rail_1911": ((1, 1), (1, 0.3, -0.4)),
           "barrel_1911_threaded": ((2, 1), (1, 0.0, 0.15))})


def m9():
    """The Beretta M9 from the right side (2x1) with its 15-round magazine, and both
    magazines on their own, from m9_build.py's glbs."""
    for glb, out, fp, view in [("m9.glb", "m9", (2, 1), (1, 0.0, 0.06)),
                               ("mag_m9.glb", "mag_m9", (1, 1), (1, 0.1, 0.05)),
                               ("mag_m9_20.glb", "mag_m9_20", (1, 2), (1, 0.1, 0.05))]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "m9", glb))
        for o in [o for o in sc.objects if o.type == "MESH" and o.name == "Mag20"]:
            bpy.data.objects.remove(o)
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def m16a2():
    """The M16A2 from the right side (6x2), with its 30-round magazine, from m16a2.glb (m16a2_import.py)."""
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "m16a2", "m16a2.glb"))
    meshes = [o for o in sc.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    frame_and_render(sc, meshes, (1, 0.0, 0.06), (6, 2), os.path.join(OUT, "m16a2.png"))


def m1897():
    """The Winchester 1897s from the right side (6x2): the trench gun and the riot gun (m1897_build.py)."""
    for glb, out in [("m1897_trench.glb", "m1897"), ("m1897_riot.glb", "m1897_riot")]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "m1897", glb))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, (1, 0.0, 0.05), (6, 2), os.path.join(OUT, out + ".png"))


def benelli():
    """The Benelli M4 from the right side (6x2), from benelli.glb (benelli_build.py)."""
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "benelli", "benelli.glb"))
    meshes = [o for o in sc.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    frame_and_render(sc, meshes, (1, 0.0, 0.06), (6, 2), os.path.join(OUT, "benelli_m4.png"))


def python():
    """The Colt Python from the left side (3x2), and a loaded speedloader (1x1)."""
    for glb, out, fp, view in [("python.glb", "python", (3, 2), (1, 0.0, 0.06)),
                               ("speedloader_357.glb", "speedloader_357", (1, 1), (1, 0.6, 0.4))]:
        sc = reset()
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "python", glb))
        meshes = [o for o in sc.objects if o.type == "MESH"]
        bpy.context.view_layer.update()
        for o in meshes:
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
        frame_and_render(sc, meshes, view, fp, os.path.join(OUT, out + ".png"))


def r700():
    """The Remington 700 from the right side (6x2), from r700_build.py's glb."""
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "r700", "r700.glb"))
    meshes = [o for o in sc.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    frame_and_render(sc, meshes, (1, 0.0, 0.05), (6, 2), os.path.join(OUT, "r700.png"))


def c4():
    """The C4 breaching charge (1x2), face on with a little turn (c4_build.py)."""
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "c4", "c4_charge.glb"))
    meshes = [o for o in sc.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    frame_and_render(sc, meshes, (0.35, -1.0, 0.2), (1, 2), os.path.join(OUT, "c4_charge.png"))


def m67():
    """The M67 grenade (1x1), turned to show the spoon and the ring (m67_build.py)."""
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "m67", "m67.glb"))
    meshes = [o for o in sc.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    frame_and_render(sc, meshes, (-0.15, -1.0, 0.12), (1, 1), os.path.join(OUT, "m67.png"))


def dynamite():
    """A stick of dynamite (1x2), standing, the fuse curling over the top (dynamite_build.py)."""
    sc = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "dynamite", "dynamite.glb"))
    meshes = [o for o in sc.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    frame_and_render(sc, meshes, (0.25, -1.0, 0.1), (1, 2), os.path.join(OUT, "dynamite.png"))


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[2] == "gear":
        os.makedirs(OUT, exist_ok=True)
        for gid in sys.argv[3:] or list(GEAR) + list(FACTION_GEAR):
            (faction_icon if gid in FACTION_GEAR else gear_icon)(gid)
    elif len(sys.argv) > 2 and sys.argv[2] == "optics":
        parts(OPTICS)
    elif len(sys.argv) > 2 and sys.argv[2] == "m4parts":
        parts(M4PARTS)
    elif len(sys.argv) > 2 and sys.argv[2] == "m500parts":
        parts(M500PARTS)
    elif len(sys.argv) > 2 and sys.argv[2] == "mp5":
        mp5()
    elif len(sys.argv) > 2 and sys.argv[2] == "r700":
        r700()
    elif len(sys.argv) > 2 and sys.argv[2] == "scope":
        parts({"scope_mildot": OPTICS["scope_mildot"]})
    elif len(sys.argv) > 2 and sys.argv[2] == "mp5parts":
        parts(MP5PARTS)
    elif len(sys.argv) > 2 and sys.argv[2] == "akm":
        akm()
        parts(AKPARTS)
    elif len(sys.argv) > 2 and sys.argv[2] == "fun":
        fun_guns(sys.argv[3:])
    elif len(sys.argv) > 2 and sys.argv[2] == "ump45":
        ump45()
        parts(UMPPARTS)
    elif len(sys.argv) > 2 and sys.argv[2] == "marlin":
        marlin()
    elif len(sys.argv) > 2 and sys.argv[2] == "aug":
        aug()
    elif len(sys.argv) > 2 and sys.argv[2] == "m14":
        m14()
    elif len(sys.argv) > 2 and sys.argv[2] == "thompson":
        thompson()
    elif len(sys.argv) > 2 and sys.argv[2] == "mp40":
        mp40()
    elif len(sys.argv) > 2 and sys.argv[2] == "m1911":
        m1911s()
    elif len(sys.argv) > 2 and sys.argv[2] == "glock18":
        glock18()
    elif len(sys.argv) > 2 and sys.argv[2] == "ppsh":
        ppsh()
    elif len(sys.argv) > 2 and sys.argv[2] == "fal":
        fal()
    elif len(sys.argv) > 2 and sys.argv[2] == "scar":
        scar()
    elif len(sys.argv) > 2 and sys.argv[2] == "saiga":
        saiga()
    elif len(sys.argv) > 2 and sys.argv[2] == "stg44":
        stg44()
    elif len(sys.argv) > 2 and sys.argv[2] == "garand":
        garand()
    elif len(sys.argv) > 2 and sys.argv[2] == "k98":
        k98()
    elif len(sys.argv) > 2 and sys.argv[2] == "glock30":
        glock30()
        parts(GLOCKPARTS)
    elif len(sys.argv) > 2 and sys.argv[2] == "m9":
        m9()
    elif len(sys.argv) > 2 and sys.argv[2] == "python":
        python()
    elif len(sys.argv) > 2 and sys.argv[2] == "m16a2":
        m16a2()
    elif len(sys.argv) > 2 and sys.argv[2] == "benelli":
        benelli()
    elif len(sys.argv) > 2 and sys.argv[2] == "c4":
        c4()
    elif len(sys.argv) > 2 and sys.argv[2] == "m1897":
        m1897()
    elif len(sys.argv) > 2 and sys.argv[2] == "dynamite":
        dynamite()
    elif len(sys.argv) > 2 and sys.argv[2] == "m67":
        m67()
    elif len(sys.argv) > 2 and sys.argv[2] == "mac10":
        mac10()
        parts(MAC10PARTS)
    elif len(sys.argv) > 2 and sys.argv[2] == "m500":
        m500()
    elif len(sys.argv) > 2 and sys.argv[2] == "m4":
        m4()
    elif len(sys.argv) > 2 and sys.argv[2] == "weapons":
        weapons()
        parts()
        parts(OPTICS)
        parts(M4PARTS)
        parts(M500PARTS)
        parts(MP5PARTS)
        mp5()
        mac10()
        parts(MAC10PARTS)
        glock30()
        parts(GLOCKPARTS)
        m9()
        python()
        m16a2()
        benelli()
        akm()
        parts(AKPARTS)
        ump45()
        parts(UMPPARTS)
        thompson()
        fun_guns()
        mp40()
        m14()
        aug()
        marlin()
    else:
        main()
        weapons()
        parts()
        parts(OPTICS)
        parts(M4PARTS)
        parts(M500PARTS)
