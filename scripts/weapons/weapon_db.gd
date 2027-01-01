class_name WeaponDB
extends RefCounted
## Every gun, knife and attachment, as data. Adding a gun = an entry in WEAPONS
## (plus its model); adding a part = an entry in PARTS (plus its model).
##
## Attachments work like Tarkov: a weapon has named SLOTS; each slot accepts part
## TYPES; a part can bring SLOTS of its own (a threaded barrel brings a muzzle
## slot, a rail adapter brings a tactical slot), so the build is a tree.
## Magazines plug into a slot too (accepting a magazine FAMILY), which is how one
## gun can take 7- and 8-round mags and a rifle later takes any STANAG mag.
##
## Weapon fields:
##   name, short (its label on a grid square; default: the name's last word), kind (pistol/rifle/smg/shotgun/knife), slot (primary/sidearm/melee),
##   caliber, action (semi/auto/bolt/pump), modes, rpm, barrel_in (inches; the
##   ammo data is measured from a 5 in pistol barrel), weight (kg, bare), size
##   (grid squares), ergo (0-100: aim speed, sway), recoil (1.0 = a 1911 with ball),
##   moa (mechanical accuracy), scene (model), sound, slots, rig (how it's handled
##   and animated: see RIG_DEFAULTS).
## Slot fields: accepts (part types or a magazine family), required (gun won't work
##   without it; can only be swapped), default (part id it comes with), at
##   (attach point in gun space, for parts modelled around their own mount), parent
##   (model node the part rides on, e.g. "Slide").
## Optics (part type "optic") set the sight picture: the aimed pose puts your eye on
##   the optic's axis. Optic fields: axis_h (m, optical axis above the mount),
##   magnification (1 = red dot / holographic), fov (true field of view, degrees, for
##   magnified ones), eye_relief (m behind `ocular_z`, the rear of the eyepiece, in the
##   part's own space; red dots have no fixed eye position: your eye stays where it
##   is with the iron sights), reticle ({kind: "dot"/"holo"/"chevron", moa: dot size,
##   ring: ring radius MOA, color}).
## Part fields also: arms (first-person arms to use instead of the rig's: a stock that
##   changes where the hand goes), muzzle_z (the gun's muzzle moves there: a longer barrel),
##   beam_at (where a built-in light shines from, in the part's space),
##   capacity (a side saddle: shells it carries, in the item's `shells`),
##   model_mesh_only (hide only the model node's own mesh when off: parts ride on it),
##   flash_scale (muzzle flash size: a brake makes it bigger, a
##   three-prong smaller), model_node (the part is this node of the gun's own model: it's
##   hidden when the part comes off; a part with a scene too uses its scene only on a gun
##   whose model hasn't got that node: the 1911s' grips and sights), blocks (slots on the same owner it covers: the
##   carry handle sits over the rear sight's spot on the rail), fold (a folding stock: the
##   values that replace the part's own while it's pulled out - item meta "extended" -
##   including model_node, and view: first-person poses over the rig's), view (poses).
## Part fields: name, type, weight, size_add (extra squares the gun takes up), ergo,
##   recoil (fraction: -0.1 = 10% less), barrel_in, loudness (1 = unsuppressed),
##   loudness_sub (a can's loudness with a load that's subsonic from this barrel: no crack),
##   ads (aim speed multiplier), glow (tritium sights), light ({range, energy,
##   angle}), length (m added at the muzzle), flash (false = hides muzzle flash),
##   sound (replaces the gunshot), scene (model; "" = part of the base model),
##   on_mount (modelled around its mount point -> placed at the slot's `at`),
##   slots (slots this part brings), arms (first-person arms while it's on: a foregrip), description.
## Slot fields: accepts, required, default, at, parent, magazine, ids, bare_z, roll (radians about the
##   bore: a part built for a bottom rail turned onto a side rail).

const WEAPONS := {
	"m1911": {
		# weight: the frame and slide; the barrel, grips and sights are parts (1.06 kg in all, 37.5 oz).
		name = "Colt Government Model", short = "Government", kind = "pistol", slot = "sidearm", caliber = ".45 ACP", action = "semi", modes = ["semi"], rpm = 0,
		barrel_in = 5.0, weight = 0.85, size = Vector2i(2, 1), ergo = 60, recoil = 1.0, moa = 3.0,
		scene = "res://assets/weapons/m1911/m1911.glb", sound = "shot_45", value = 600,
		description = "The stainless Government Model .45: 5 in barrel, 7 + 1, small fixed sights 6.5 in apart, rosewood double-diamond grips. Drop parts or a magazine on it, or Y to open it up.",
		rig = {
			# The grip runs at 17 degrees; every 1911 sight set's tops are 20.4 mm over the bore.
			mag_axis = Vector3(0.0, -0.955, 0.296),
			view = {aim = Vector3(0.0, -0.0204, -0.40), arms = "res://assets/viewmodels/arms/arms_m1911.glb"},
			tp = {grip = Vector3(0.0, -0.064, 0.045)},
		},
		slots = {
			barrel = {accepts = ["barrel_1911"], required = true, default = "barrel_1911_gi", parent = "Slide"},
			grips = {accepts = ["grips_1911"], required = true, default = "grips_1911_walnut"},
			sights = {accepts = ["sights_1911"], required = true, default = "sights_1911_gi", parent = "Slide"},
			mount = {accepts = ["mount_1911"]},
			magazine = {accepts = ["mag_1911"], magazine = true},
		},
	},
	"m1911_ww1": {
		name = "M1911 (WWI)", short = "M1911", kind = "pistol", slot = "sidearm", caliber = ".45 ACP", action = "semi", modes = ["semi"], rpm = 0,
		barrel_in = 5.0, weight = 0.89, size = Vector2i(2, 1), ergo = 56, recoil = 1.0, moa = 3.2,
		scene = "res://assets/weapons/m1911_ww1/m1911_ww1.glb", sound = "shot_45", value = 1400,
		description = "A First World War M1911, its bluing worn thin: the long trigger, a flat mainspring housing with a lanyard loop, tiny sights, fine rear serrations and walnut double-diamond grips. 5 in barrel, 7 + 1; every 1911 part and magazine fits. Drop parts or a magazine on it, or Y to open it up.",
		rig = {
			# The grip runs at 17 degrees; every 1911 sight set's tops are 20.4 mm over the bore.
			mag_axis = Vector3(0.0, -0.955, 0.296),
			view = {aim = Vector3(0.0, -0.0204, -0.40), arms = "res://assets/viewmodels/arms/arms_m1911.glb"},
			tp = {grip = Vector3(0.0, -0.064, 0.045)},
		},
		slots = {
			barrel = {accepts = ["barrel_1911"], required = true, default = "barrel_1911_gi", parent = "Slide"},
			grips = {accepts = ["grips_1911"], required = true, default = "grips_1911_ww1"},
			sights = {accepts = ["sights_1911"], required = true, default = "sights_1911_gi", parent = "Slide"},
			mount = {accepts = ["mount_1911"]},
			magazine = {accepts = ["mag_1911"], magazine = true},
		},
	},
	"m1911_tac": {
		name = "1911 Tactical", short = "1911 Tac", kind = "pistol", slot = "sidearm", caliber = ".45 ACP", action = "semi", modes = ["semi"], rpm = 0,
		barrel_in = 5.0, weight = 0.96, size = Vector2i(2, 1), ergo = 64, recoil = 0.92, moa = 2.5,
		scene = "res://assets/weapons/m1911_tac/m1911_tac.glb", sound = "shot_45", value = 1100,
		description = "A modern railed 1911 in black: a Picatinny rail on the dust cover for a light, a beavertail grip safety with a memory bump, an ambidextrous safety, Novak-style 3-dot sights, flat trigger, G10 grips and a flared magwell. 5 in barrel; takes every 1911 magazine and part. Drop parts or a magazine on it, or Y to open it up.",
		rig = {
			# The grip runs at 17 degrees; every 1911 sight set's tops are 20.4 mm over the bore.
			mag_axis = Vector3(0.0, -0.955, 0.296),
			view = {aim = Vector3(0.0, -0.0204, -0.40), arms = "res://assets/viewmodels/arms/arms_m1911.glb"},
			tp = {grip = Vector3(0.0, -0.064, 0.045)},
		},
		slots = {
			barrel = {accepts = ["barrel_1911"], required = true, default = "barrel_1911_gi", parent = "Slide"},
			grips = {accepts = ["grips_1911"], required = true, default = "grips_1911_g10"},
			sights = {accepts = ["sights_1911"], required = true, default = "sights_1911_novak", parent = "Slide"},
			# Its own rail, under the dust cover: a light clamps straight on.
			tactical = {accepts = ["tactical_rail"], at = Vector3(0.0, -0.0276, -0.072)},
			magazine = {accepts = ["mag_1911"], magazine = true},
		},
	},
	"glock30": {
		name = "Glock 30 Gen4", kind = "pistol", slot = "sidearm", caliber = ".45 ACP", action = "semi", modes = ["semi"], rpm = 0,
		barrel_in = 3.78, weight = 0.555, size = Vector2i(2, 1), ergo = 64, recoil = 1.1, moa = 3.5,
		# (675 g without a magazine: 555 g plus its barrel and the optic cut's cover plate)
		scene = "res://assets/weapons/glock30/glock30.glb", sound = "shot_45", value = 650,
		description = "Subcompact .45: polymer frame, 3.78 in barrel, 10 + 1 (the Glock 21's 13-round magazine fits too). Polymer sights 5.9 in apart, an accessory rail for a light, and an optic cut under a cover plate. Drop parts or a magazine on it, or Y to open it up.",
		rig = {
			anim = "pistol", travel = 0.04, cycle = 0.075, reload = 1.6, reload_empty = 2.1, mag_axis = Vector3(0.0, -0.927, 0.375),
			mag_drop = 0.12, zero_m = 22.86, zero_ammo = "45_1_fmj230", casing = Vector2(0.006, 0.023), flash = 0.095,
			recoil_k = 0.8, view_kick = 1.0 / 3.4, bloom = 0.5, sight_hold = 0.12, hip_spread = 1.7, auto_climb = 1.0,
			# Which piece of the model's Magazine shows for which magazine (the 13-rounder sticks out).
			mag_models = {mag_g30 = "Mag10", mag_g21 = "Mag13"},
			view = {
				hip = Vector3(0.072, -0.058, -0.215), hip_rot = Vector3(2.0, 4.0, -3.0),
				aim = Vector3(0.0, -0.0169, -0.40), sprint = Vector3(0.05, -0.15, -0.21), sprint_rot = Vector3(-38.0, 22.0, 12.0),
				reload_pos = Vector3(-0.02, 0.025, 0.03), reload_rot = Vector3(18.0, -10.0, 32.0), kick_pos = Vector3(0.0, 0.01, 0.05), kick_rot = 15.0,
				arms = "res://assets/viewmodels/arms/arms_glock30.glb",
			},
			tp = {grip = Vector3(0.0, -0.06, 0.045), left = Vector3(-0.035, -0.095, 0.09)},
		},
		slots = {
			barrel = {accepts = ["barrel_g30"], required = true, default = "barrel_g30", parent = "Slide"},
			# The optic cut in the slide: a cover plate, or the adapter plate for a pistol dot.
			optic_cut = {accepts = ["plate_g30"], default = "cover_g30", parent = "Slide"},
			# The frame's own rail, under the dust cover.
			tactical = {accepts = ["tactical_rail"], at = Vector3(0.0, -0.0295, -0.068)},
			magazine = {accepts = ["glock_45"], magazine = true},
		},
	},
	"glock18": {
		name = "Glock 18", kind = "pistol", slot = "sidearm", caliber = "9x19mm", action = "auto", modes = ["semi", "auto"], rpm = 1150,
		barrel_in = 4.49, weight = 0.62, size = Vector2i(2, 1), ergo = 62, recoil = 0.75, moa = 3.5,
		scene = "res://assets/weapons/glock18/glock18.glb", sound = "shot_9mm", value = 1800,
		description = "The select-fire Glock 17: 9mm, 4.49 in barrel, polymer frame. The lever on the slide's left rear switches it from semi to full auto at about 1,150 rounds a minute: a 17-round magazine is gone in under a second and the muzzle climbs hard. Takes every Glock 9mm magazine: the flush 17, the 19 with its +2 extension and the 33-round stick. Polymer sights 6.5 in apart and a rail for a light. Hold Y for semi / auto.",
		rig = {
			anim = "pistol", travel = 0.05, cycle = 0.052, reload = 1.6, reload_empty = 2.1, mag_axis = Vector3(0.0, -0.927, 0.375),
			mag_drop = 0.14, zero_m = 22.86, zero_ammo = "9_1_fmj124", casing = Vector2(0.00495, 0.0192), flash = 0.08,
			recoil_k = 0.55, view_kick = 0.22, bloom = 0.4, sight_hold = 0.12, hip_spread = 1.7, auto_climb = 2.2,
			# Which piece of the model's Magazine shows for which magazine.
			mag_models = {mag_g17 = "Mag17", mag_g17_19 = "Mag19", mag_g17_33 = "Mag33"},
			view = {
				hip = Vector3(0.072, -0.058, -0.215), hip_rot = Vector3(2.0, 4.0, -3.0),
				aim = Vector3(0.0, -0.0169, -0.40), sprint = Vector3(0.05, -0.15, -0.21), sprint_rot = Vector3(-38.0, 22.0, 12.0),
				reload_pos = Vector3(-0.02, 0.025, 0.03), reload_rot = Vector3(18.0, -10.0, 32.0), kick_pos = Vector3(0.0, 0.008, 0.04), kick_rot = 11.0,
				arms = "res://assets/viewmodels/arms/arms_glock18.glb",
			},
			tp = {grip = Vector3(0.0, -0.06, 0.045), left = Vector3(-0.035, -0.095, 0.09)},
		},
		slots = {
			# The frame's rail, under the dust cover.
			tactical = {accepts = ["tactical_rail"], at = Vector3(0.0, -0.0295, -0.082)},
			magazine = {accepts = ["glock_9mm"], magazine = true},
		},
	},
	"m9": {
		name = "Beretta M9", kind = "pistol", slot = "sidearm", caliber = "9x19mm", action = "semi", modes = ["semi"], rpm = 0,
		barrel_in = 4.92, weight = 0.95, size = Vector2i(2, 1), ergo = 60, recoil = 0.85, moa = 3.0,
		scene = "res://assets/weapons/m9/m9.glb", sound = "shot_9mm", value = 700,
		description = "The US service pistol from 1985: 9mm, 4.9 in barrel, 15 + 1. Open-top slide, an exposed hammer, a safety/decocker on the slide, three-dot sights 6.2 in apart. Takes the 20-round extended magazine too.",
		rig = {
			anim = "pistol", travel = 0.05, cycle = 0.075, reload = 1.7, reload_empty = 2.2, mag_axis = Vector3(0.0, -0.969, 0.248),
			mag_drop = 0.14, zero_m = 22.86, zero_ammo = "9_1_fmj124", casing = Vector2(0.00495, 0.0192), flash = 0.09,
			recoil_k = 0.72, view_kick = 1.0 / 3.9, bloom = 0.45, sight_hold = 0.12, hip_spread = 1.6, auto_climb = 1.0,
			# Which piece of the model's Magazine shows for which magazine (the 20-rounder sticks out).
			mag_models = {mag_m9 = "Mag15", mag_m9_20 = "Mag20"},
			view = {
				hip = Vector3(0.072, -0.06, -0.225), hip_rot = Vector3(2.0, 4.0, -3.0),
				aim = Vector3(0.0, -0.011, -0.42), sprint = Vector3(0.05, -0.15, -0.22), sprint_rot = Vector3(-38.0, 22.0, 12.0),
				reload_pos = Vector3(-0.02, 0.025, 0.03), reload_rot = Vector3(18.0, -10.0, 32.0), kick_pos = Vector3(0.0, 0.01, 0.05), kick_rot = 14.0,
				arms = "res://assets/viewmodels/arms/arms_m9.glb",
			},
			tp = {grip = Vector3(0.0, -0.075, 0.055), left = Vector3(-0.035, -0.11, 0.1)},
		},
		slots = {
			magazine = {accepts = ["beretta_9"], magazine = true},
		},
	},
	"python": {
		name = "Colt Python", kind = "pistol", slot = "sidearm", caliber = ".357 Magnum", action = "revolver", modes = ["semi"], rpm = 0,
		barrel_in = 6.0, weight = 1.36, size = Vector2i(3, 2), ergo = 50, recoil = 1.0, moa = 2.0,
		scene = "res://assets/weapons/python/python.glb", sound = "shot_357", value = 2400,
		description = "Colt's .357 Magnum revolver (the 2020 Python): 6 in vent-rib barrel with the full underlug, six shots, double action. Takes .38 Special too. Swing the cylinder out to reload: a speedloader, or a round at a time.",
		rig = {
			anim = "revolver", travel = 0.0, cycle = 0.32, reload = 0.85, reload_empty = 0.75, speed_time = 0.7,
			crane_deg = 78.0, cyl_step = -60.0, hammer_cock = 42.0, da_interval = 0.3,
			mag_axis = Vector3(0.0, -1.0, 0.0), mag_drop = 0.0, zero_m = 22.86, zero_ammo = "357_1_jhp125",
			casing = Vector2(0.0048, 0.033), flash = 0.16,
			recoil_k = 0.62, view_kick = 1.0 / 3.0, bloom = 0.55, sight_hold = 0.1, hip_spread = 1.7, auto_climb = 1.0,
			view = {
				hip = Vector3(0.075, -0.065, -0.24), hip_rot = Vector3(2.0, 4.0, -3.0),
				aim = Vector3(0.0, -0.0212, -0.36), sprint = Vector3(0.05, -0.15, -0.22), sprint_rot = Vector3(-38.0, 22.0, 12.0),
				reload_pos = Vector3(-0.07, 0.05, 0.05), reload_rot = Vector3(60.0, 45.0, -20.0), kick_pos = Vector3(0.0, 0.012, 0.055), kick_rot = 18.0,
				arms = "res://assets/viewmodels/arms/arms_python.glb",
			},
			tp = {grip = Vector3(0.0, -0.075, 0.07), left = Vector3(-0.035, -0.11, 0.11)},
		},
		slots = {
			magazine = {accepts = ["cyl_python"], magazine = true, required = true, default = "cyl_python"},
		},
	},
	"m4a1": {
		name = "M4A1 carbine", kind = "rifle", slot = "primary", caliber = "5.56 NATO", action = "auto", modes = ["semi", "auto"], rpm = 800,
		barrel_in = 14.5, weight = 2.95, size = Vector2i(5, 2), ergo = 52, recoil = 1.0, moa = 1.5,   # barrel; ammo adds its own (M855: ~3.4 MOA total)
		scene = "res://assets/weapons/m4a1/m4a1.glb", sound = "shot_556", value = 1800,
		description = "14.5 in select-fire carbine: flat-top upper with a detachable carry handle, quad rail, 1/2-28 threaded muzzle. Hold Y for semi / auto.",
		rig = {
			anim = "rifle", travel = 0.075, cycle = 0.062, reload = 2.3, reload_empty = 2.7, mag_axis = Vector3(0.0, -0.99, -0.12),
			mag_drop = 0.26, zero_m = 45.72, zero_ammo = "556_1_m193", casing = Vector2(0.0048, 0.045), flash = 0.16,
			recoil_k = 0.42, view_kick = 0.12, bloom = 0.22, sight_hold = 0.06, hip_spread = 1.2, auto_climb = 0.85,
			view = {
				hip = Vector3(0.12, -0.145, -0.27), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0649, -0.2128), sprint = Vector3(0.06, -0.16, -0.291), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.004, 0.035), kick_rot = 5.0,
				arms = "res://assets/viewmodels/arms/arms_rifle.glb",
			},
			tp = {grip = Vector3(0.0, -0.078, 0.156), left = Vector3(-0.03, -0.046, -0.116)},
		},
		slots = {
			handguard = {accepts = ["handguard_m4"], required = true, default = "rail_m4_quad"},
			stock = {accepts = ["stock_m4"], required = true, default = "stock_m4_6pos"},
			# The flat-top rail on the upper: the carry handle, or an optic up front and a
			# flip-up rear sight at the back.
			upper_rail = {accepts = ["rsight_m4", "optic"], default = "carry_m4", at = Vector3(0.0, 0.0304, 0.035)},
			rear_sight = {accepts = ["buis_rear"], at = Vector3(0.0, 0.0304, 0.118)},
			# 1/2-28 thread on the barrel; devices are modelled from the thread shoulder.
			# bare_z: where the muzzle is with nothing on (the end of the barrel).
			muzzle = {accepts = ["muzzle_556"], default = "fh_a2", at = Vector3(0.0, 0.0, -0.3703), bare_z = -0.386},
			magazine = {accepts = ["stanag"], magazine = true},
		},
	},
	"scar_l": {
		name = "FN SCAR-L", kind = "rifle", slot = "primary", caliber = "5.56 NATO", action = "auto", modes = ["semi", "auto"], rpm = 600,
		barrel_in = 16.0, weight = 2.75, size = Vector2i(4, 2), ergo = 50, recoil = 0.85, moa = 1.3,   # 3.27 kg with its stock and flash hider
		scene = "res://assets/weapons/scar/scar.glb", sound = "shot_556", value = 3200,
		description = "FN's modular 5.56 rifle: a 16 in barrel in an aluminium upper with a Picatinny rail its whole length (and rails on the sides and bottom up front), a polymer lower that takes any STANAG magazine, the charging handle on the left, folding sights (an aperture at the back, a hooded post in front: both fold flat for an optic). Semi / auto at about 600 rounds a minute. The stock folds to the right: open the gun (Y) and press Y on it. 7.2 lb.",
		rig = {
			anim = "rifle", travel = 0.095, cycle = 0.07, reload = 2.4, reload_empty = 2.9, mag_axis = Vector3(0.0, -0.99, -0.12),
			mag_drop = 0.26, zero_m = 45.72, zero_ammo = "556_1_m193", casing = Vector2(0.0048, 0.045), flash = 0.15,
			recoil_k = 0.4, view_kick = 0.11, bloom = 0.22, sight_hold = 0.06, hip_spread = 1.2, auto_climb = 0.8,
			view = {
				# Stock folded: held out, the eye 12 in behind the peep.
				hip = Vector3(0.11, -0.13, -0.36), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.086, -0.4741), sprint = Vector3(0.06, -0.16, -0.33), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.006, 0.05), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_scar.glb",
			},
			tp = {grip = Vector3(0.0, -0.075, 0.155), left = Vector3(-0.03, -0.03, -0.14)},
		},
		slots = {
			stock = {accepts = ["stock_scar"], default = "stock_scar"},
			# The rail on top of the upper: an optic over the receiver (the folding irons lie
			# down when one goes on).
			upper_rail = {accepts = ["optic"], at = Vector3(0.0, 0.0481, 0.06)},
			# The bottom rail up front: a light.
			tactical = {accepts = ["tactical_rail"], at = Vector3(0.0, -0.0292, -0.175)},
			# 1/2-28 thread; devices are modelled from the thread shoulder.
			muzzle = {accepts = ["muzzle_556"], default = "fh_scar", at = Vector3(0.0, 0.0, -0.3934), bare_z = -0.4064},
			magazine = {accepts = ["stanag"], magazine = true},
		},
	},
	"m16a2": {
		name = "M16A2 rifle", kind = "rifle", slot = "primary", caliber = "5.56 NATO", action = "auto", modes = ["semi", "burst"], rpm = 800,
		barrel_in = 20.0, weight = 3.4, size = Vector2i(6, 2), ergo = 44, recoil = 0.9, moa = 1.2,   # rifle-length gas and a heavier gun: softer than the M4
		scene = "res://assets/weapons/m16a2/m16a2.glb", sound = "shot_556", value = 1600,
		description = "The 1980s service rifle: 20 in barrel, fixed A2 stock, round ribbed handguards, fixed carry handle with the A2 rear sight. Three-round burst in place of full auto. Faster with the same 5.56 than the M4, longer and heavier. Takes the M4's magazines and muzzle devices. Hold Y for semi / burst.",
		rig = {
			anim = "rifle", travel = 0.075, cycle = 0.075, reload = 2.3, reload_empty = 2.7, mag_axis = Vector3(0.0, -0.99, -0.12),
			mag_drop = 0.26, zero_m = 45.72, zero_ammo = "556_1_m193", casing = Vector2(0.0048, 0.045), flash = 0.14,
			recoil_k = 0.38, view_kick = 0.11, bloom = 0.2, sight_hold = 0.07, hip_spread = 1.25, auto_climb = 0.75,
			# The A2 selector: safe forward, semi up, burst to the rear.
			selector_angles = {safe = 0.0, semi = 90.0, burst = 180.0},
			view = {
				hip = Vector3(0.12, -0.145, -0.27), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0649, -0.2128), sprint = Vector3(0.06, -0.16, -0.291), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.004, 0.032), kick_rot = 4.5,
				arms = "res://assets/viewmodels/arms/arms_m16a2.glb",
			},
			tp = {grip = Vector3(0.0, -0.078, 0.156), left = Vector3(-0.03, -0.048, -0.186)},
		},
		slots = {
			# Same 1/2-28 thread as the M4, 5.5 in further out. bare_z: the end of the barrel.
			muzzle = {accepts = ["muzzle_556"], default = "fh_a2", at = Vector3(0.0, 0.0, -0.51), bare_z = -0.5257},
			magazine = {accepts = ["stanag"], magazine = true},
		},
	},
	"akm": {
		name = "AKM", kind = "rifle", slot = "primary", caliber = "7.62x39", action = "auto", modes = ["semi", "auto"], rpm = 600,
		barrel_in = 16.3, weight = 3.1, size = Vector2i(5, 2), ergo = 48, recoil = 1.3, moa = 2.5,
		scene = "res://assets/weapons/akm/akm.glb", sound = "shot_762", value = 1500,
		description = "Kalashnikov's modernized rifle in 7.62x39: stamped receiver, wood stock and handguards, 16.3 in barrel with the slant brake, 30-round steel magazines. Hits harder and kicks harder than the M4; the brake pulls the muzzle down and right. A dovetail down the left side takes a side mount. Hold Y for semi / auto.",
		rig = {
			anim = "rifle", travel = 0.105, cycle = 0.1, reload = 2.6, reload_empty = 3.1, mag_axis = Vector3(0.0, -0.957, -0.29),
			mag_drop = 0.24, zero_m = 91.44, zero_ammo = "762_1_ps", casing = Vector2(0.0056, 0.039), flash = 0.17,
			recoil_k = 0.5, view_kick = 0.15, bloom = 0.26, sight_hold = 0.07, hip_spread = 1.25, auto_climb = 1.0,
			# The safety lever on the right: safe at the top, auto in the middle, semi at the bottom.
			selector_angles = {safe = 0.0, auto = -11.0, semi = -22.0},
			view = {
				hip = Vector3(0.12, -0.13, -0.27), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0485, -0.239), sprint = Vector3(0.06, -0.16, -0.29), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.005, 0.04), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_akm.glb",
			},
			tp = {grip = Vector3(0.0, -0.07, 0.17), left = Vector3(-0.03, -0.02, -0.13)},
		},
		slots = {
			# The 14x1 left-hand thread: the slant brake, or a can. bare_z: the end of the barrel.
			muzzle = {accepts = ["muzzle_akm"], default = "brake_ak", at = Vector3(0.0, 0.0, -0.4075), bare_z = -0.415},
			# The dovetail rail down the left side of the receiver.
			mount = {accepts = ["mount_ak"]},
			magazine = {accepts = ["ak_762"], magazine = true},
		},
	},
	"m500": {
		name = "Mossberg 500", kind = "shotgun", slot = "primary", caliber = "12 gauge", action = "pump", modes = ["pump"], rpm = 0,
		barrel_in = 18.5, weight = 1.71, size = Vector2i(6, 2), ergo = 46, recoil = 1.0, moa = 4.0,   # slug accuracy from the bead; buckshot patterns are the load's own
		# (weight is the receiver, tube and action: barrel 0.75, stock 0.45 and forend 0.15 make the 3.06 kg gun)
		scene = "res://assets/weapons/m500/m500.glb", sound = "shot_12ga", value = 450,
		description = "12 gauge pump, 18.5 in cylinder-bore barrel, bead sight, 5 + 1. Pumps itself when you let go of the trigger. X loads shells one at a time from your rig and pockets (any mix; the last one in comes out first).",
		rig = {
			anim = "pump", travel = 0.09, cycle = 0.42, reload = 0.42, reload_empty = 0.3, mag_axis = Vector3.ZERO, mag_drop = 0.0,
			zero_m = 22.86, zero_ammo = "12_1_00buck", casing = Vector2(0.0105, 0.064), flash = 0.24,
			recoil_k = 0.36, view_kick = 0.075, bloom = 0.7, sight_hold = 0.1, hip_spread = 1.3, auto_climb = 1.0,
			view = {
				hip = Vector3(0.11, -0.12, -0.30), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.032, -0.38), sprint = Vector3(0.06, -0.16, -0.30), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.02, 0.025, 0.0), reload_rot = Vector3(6.0, 4.0, -24.0), kick_pos = Vector3(0.0, 0.006, 0.05), kick_rot = 7.0,
				arms = "res://assets/viewmodels/arms/arms_shotgun.glb",
			},
			tp = {grip = Vector3(0.0, -0.06, 0.17), left = Vector3(-0.03, -0.05, -0.2)},
		},
		slots = {
			barrel = {accepts = ["barrel_m500"], required = true, default = "barrel_m500_18"},
			stock = {accepts = ["stock_m500"], required = true, default = "stock_m500_std"},
			# The forend rides the action bars: whatever's on it moves with the pump.
			forend = {accepts = ["forend_m500"], required = true, default = "forend_m500_std", parent = "Forend"},
			side_saddle = {accepts = ["saddle_m500"]},
			magazine = {accepts = ["tube_m500"], magazine = true, required = true, default = "tube_m500"},
		},
	},
	"m1897": {
		name = "Winchester 1897 Trench", kind = "shotgun", slot = "primary", caliber = "12 gauge", action = "pump", modes = ["pump"], rpm = 0,
		barrel_in = 20.0, weight = 3.63, size = Vector2i(6, 2), ergo = 44, recoil = 1.0, moa = 4.0,
		scene = "res://assets/weapons/m1897/m1897_trench.glb", sound = "shot_12ga", value = 1800,
		description = "The trench gun: a Winchester Model 1897 12 gauge pump with a 20 in cylinder-bore barrel under a ventilated steel heat shield, the bayonet adapter and lug on the muzzle, a bead sight, 5 + 1. An exposed hammer and no trigger disconnector: hold the trigger and it fires every time you close the slide (slam fire). Pumps itself when you let go of the trigger. X loads shells one at a time from your rig and pockets (the last one in comes out first).",
		rig = {
			# slam_fire: no trigger disconnector - hold the trigger and it fires every time the action closes.
			anim = "pump", slam_fire = true, travel = 0.09, cycle = 0.45, reload = 0.42, reload_empty = 0.3, mag_axis = Vector3.ZERO, mag_drop = 0.0,
			zero_m = 22.86, zero_ammo = "12_1_00buck", casing = Vector2(0.0105, 0.064), flash = 0.24,
			recoil_k = 0.37, view_kick = 0.078, bloom = 0.7, sight_hold = 0.1, hip_spread = 1.3, auto_climb = 1.0,
			view = {
				hip = Vector3(0.11, -0.11, -0.31), hip_rot = Vector3(1.5, 2.5, -5.0),
				# The eye on the line from the top of the receiver to the bead (m1897_dims.json).
				aim = Vector3(0.0, -0.0156, -0.32), sprint = Vector3(0.06, -0.15, -0.30), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.02, 0.025, 0.0), reload_rot = Vector3(6.0, 4.0, -24.0), kick_pos = Vector3(0.0, 0.006, 0.05), kick_rot = 7.0,
				arms = "res://assets/viewmodels/arms/arms_m1897.glb",
			},
			tp = {pos = Vector3(0.08, -0.12, -0.36), grip = Vector3(0.0, -0.06, 0.17), right = Vector3(0.018, -0.07, 0.2), left = Vector3(-0.03, -0.05, -0.2)},
		},
		slots = {
			magazine = {accepts = ["tube_m1897"], magazine = true, required = true, default = "tube_m1897"},
		},
	},
	"m1897_riot": {
		name = "Winchester 1897 Riot", kind = "shotgun", slot = "primary", caliber = "12 gauge", action = "pump", modes = ["pump"], rpm = 0,
		barrel_in = 20.0, weight = 3.4, size = Vector2i(6, 2), ergo = 44, recoil = 1.0, moa = 4.0,
		scene = "res://assets/weapons/m1897/m1897_riot.glb", sound = "shot_12ga", value = 1100,
		description = "The riot gun: a Winchester Model 1897 12 gauge pump, 20 in cylinder-bore barrel, walnut corncob slide and straight stock, a bead sight, 5 + 1. An exposed hammer and no trigger disconnector: hold the trigger and it fires every time you close the slide (slam fire). Pumps itself when you let go of the trigger. X loads shells one at a time from your rig and pockets (the last one in comes out first).",
		rig = {
			# slam_fire: no trigger disconnector - hold the trigger and it fires every time the action closes.
			anim = "pump", slam_fire = true, travel = 0.09, cycle = 0.45, reload = 0.42, reload_empty = 0.3, mag_axis = Vector3.ZERO, mag_drop = 0.0,
			zero_m = 22.86, zero_ammo = "12_1_00buck", casing = Vector2(0.0105, 0.064), flash = 0.24,
			recoil_k = 0.37, view_kick = 0.078, bloom = 0.7, sight_hold = 0.1, hip_spread = 1.3, auto_climb = 1.0,
			view = {
				hip = Vector3(0.11, -0.11, -0.31), hip_rot = Vector3(1.5, 2.5, -5.0),
				# The eye on the line from the top of the receiver to the bead (m1897_dims.json).
				aim = Vector3(0.0, -0.0156, -0.32), sprint = Vector3(0.06, -0.15, -0.30), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.02, 0.025, 0.0), reload_rot = Vector3(6.0, 4.0, -24.0), kick_pos = Vector3(0.0, 0.006, 0.05), kick_rot = 7.0,
				arms = "res://assets/viewmodels/arms/arms_m1897.glb",
			},
			tp = {pos = Vector3(0.08, -0.12, -0.36), grip = Vector3(0.0, -0.06, 0.17), right = Vector3(0.018, -0.07, 0.2), left = Vector3(-0.03, -0.05, -0.2)},
		},
		slots = {
			magazine = {accepts = ["tube_m1897"], magazine = true, required = true, default = "tube_m1897"},
		},
	},
	"marlin1894": {
		name = "Marlin 1894 Classic", kind = "rifle", slot = "primary", caliber = ".357 Magnum", action = "lever", modes = ["lever"], rpm = 0,
		barrel_in = 18.63, weight = 2.81, size = Vector2i(6, 2), ergo = 50, recoil = 0.85, moa = 2.5,
		scene = "res://assets/weapons/marlin/marlin.glb", sound = "shot_357", value = 1100,
		description = ".357 Magnum lever action: 18.63 in barrel, walnut straight stock and forend, 9 in the tube under the barrel (.38 Special fits too). Works the lever when you let go of the trigger; X pushes rounds one at a time through the loading gate. Semi-buckhorn rear sight, brass bead under a hood.",
		rig = {
			anim = "lever", travel = 0.068, cycle = 0.5, reload = 0.5, reload_empty = 0.35, lever_deg = 48.0,
			# The lever's pin, and where the fingers sit in its loop (gun space): the right hand rides it down and up.
			lever_pin = Vector3(0.0, -0.0488, 0.0337), grip_hand = Vector3(0.0, -0.0926, 0.1246),
			mag_axis = Vector3.ZERO, mag_drop = 0.0,
			zero_m = 45.72, zero_ammo = "357_2_jsp158", casing = Vector2(0.0048, 0.033), flash = 0.16,
			recoil_k = 0.4, view_kick = 0.08, bloom = 0.35, sight_hold = 0.07, hip_spread = 1.5, auto_climb = 1.0,
			view = {
				hip = Vector3(0.11, -0.12, -0.32), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0177, -0.285), sprint = Vector3(0.06, -0.16, -0.30), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.02, 0.025, 0.0), reload_rot = Vector3(6.0, 4.0, -24.0), kick_pos = Vector3(0.0, 0.005, 0.045), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_marlin.glb",
			},
			tp = {grip = Vector3(0.0, -0.06, 0.11), left = Vector3(-0.03, -0.04, -0.15)},
		},
		slots = {
			magazine = {accepts = ["tube_1894"], magazine = true, required = true, default = "tube_1894"},
		},
	},
	"benelli_m4": {
		name = "Benelli M4 Super 90", kind = "shotgun", slot = "primary", caliber = "12 gauge", action = "auto", modes = ["semi"], rpm = 0,
		barrel_in = 18.5, weight = 3.82, size = Vector2i(6, 2), ergo = 42, recoil = 0.82, moa = 3.5,   # gas-operated and heavy: softer than the pump
		scene = "res://assets/weapons/benelli/benelli.glb", sound = "shot_12ga", value = 2400,
		description = "12 gauge semi-automatic: gas-operated, the bolt cycles itself (no pumping), 18.5 in barrel, 7 + 1, ghost-ring rear sight and post up front, a Picatinny rail on top for an optic, pistol grip and a telescoping stock (extended). X loads shells one at a time from your rig and pockets (any mix; the last one in comes out first).",
		rig = {
			# autocycle: the bolt runs back through the ejection port and forward again after every shot, the forend doesn't move.
			anim = "pump", autocycle = true, travel = 0.075, cycle = 0.1, reload = 0.4, reload_empty = 0.3, mag_axis = Vector3.ZERO, mag_drop = 0.0,
			zero_m = 22.86, zero_ammo = "12_1_00buck", casing = Vector2(0.0105, 0.064), flash = 0.26,
			recoil_k = 0.33, view_kick = 0.07, bloom = 0.6, sight_hold = 0.1, hip_spread = 1.3, auto_climb = 1.0,
			view = {
				hip = Vector3(0.10, -0.05, -0.30), hip_rot = Vector3(1.5, 2.5, -5.0),
				# Eye 3.3 in behind the ghost ring, on the line through the ring and the post (benelli_dims.json).
				aim = Vector3(0.0, -0.0291, -0.2663), sprint = Vector3(0.06, -0.09, -0.30), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.02, 0.025, 0.0), reload_rot = Vector3(6.0, 4.0, -24.0), kick_pos = Vector3(0.0, 0.006, 0.05), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_benelli.glb",
			},
			tp = {grip = Vector3(0.0, -0.1036, 0.229), left = Vector3(-0.03, -0.05, -0.11)},
		},
		slots = {
			# The rail on top (top 24.3 mm over the bore, 4.9 in long): an optic rides on it, the ghost ring stays behind it.
			optic = {accepts = ["optic"], at = Vector3(0.0, 0.0243, 0.060)},
			magazine = {accepts = ["tube_benelli"], magazine = true, required = true, default = "tube_benelli"},
		},
	},
	"saiga12k": {
		name = "Saiga-12K", kind = "shotgun", slot = "primary", caliber = "12 gauge", action = "semi", modes = ["semi"], rpm = 0,
		barrel_in = 16.9, weight = 3.15, size = Vector2i(4, 2), ergo = 40, recoil = 0.9, moa = 3.5,
		scene = "res://assets/weapons/saiga/saiga.glb", sound = "shot_12ga", value = 2200,
		description = "Russian 12 gauge semi-automatic on the Kalashnikov action: gas-operated, a 16.9 in barrel, 8-round box magazines that rock in like an AK's. AK sights (a notch on the trunnion, a post between ears on the handguard's rail). The polymer stock folds to the right side: open the gun (Y) and press Y on the stock. 7.9 lb empty.",
		rig = {
			anim = "rifle", travel = 0.115, cycle = 0.12, reload = 2.6, reload_empty = 3.3, mag_axis = Vector3(0.0, -0.93, -0.366),
			mag_drop = 0.3, zero_m = 22.86, zero_ammo = "12_1_00buck", casing = Vector2(0.0105, 0.064), flash = 0.26,
			recoil_k = 0.35, view_kick = 0.08, bloom = 0.6, sight_hold = 0.1, hip_spread = 1.3, auto_climb = 1.0,
			view = {
				# Stock folded: held out, the eye 15.7 in behind the notch.
				hip = Vector3(0.10, -0.09, -0.36), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0485, -0.3847), sprint = Vector3(0.06, -0.12, -0.30), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.007, 0.06), kick_rot = 7.0,
				arms = "res://assets/viewmodels/arms/arms_saiga.glb",
			},
			tp = {grip = Vector3(0.0, -0.08, 0.16), left = Vector3(-0.03, -0.03, -0.09)},
		},
		slots = {
			stock = {accepts = ["stock_saiga"], default = "stock_saiga"},
			magazine = {accepts = ["saiga_12"], magazine = true},
		},
	},
	"mp5a4": {
		name = "HK MP5A4", kind = "smg", slot = "primary", caliber = "9x19mm", action = "auto", modes = ["semi", "burst", "auto"], rpm = 800,
		barrel_in = 8.86, weight = 2.13, size = Vector2i(4, 2), ergo = 62, recoil = 0.55, moa = 3.5,
		# (weight without the handguard 0.09 and fixed stock 0.32: 2.54 kg all together, HK's figure)
		scene = "res://assets/weapons/mp5/mp5.glb", sound = "shot_9mm", value = 1600,
		description = "9mm submachine gun: roller-delayed blowback, fires from a closed bolt, 800 rounds a minute. Fixed stock, hooded front post and rotary diopter drum (340 mm sight radius). Hold Y for semi / 3-round burst / auto.",
		rig = {
			anim = "rifle", travel = 0.05, cycle = 0.075, reload = 2.4, reload_empty = 3.1, mag_axis = Vector3(0.0, -0.995, -0.07),
			mag_drop = 0.22, zero_m = 22.86, zero_ammo = "9_1_fmj124", casing = Vector2(0.00495, 0.0192), flash = 0.1,
			recoil_k = 0.3, view_kick = 0.07, bloom = 0.16, sight_hold = 0.05, hip_spread = 1.0, auto_climb = 0.55,
			view = {
				hip = Vector3(0.12, -0.135, -0.29), hip_rot = Vector3(1.5, 2.5, -5.0),
				# Eye on the sight line 3.5 in behind the drum's aperture.
				aim = Vector3(0.0, -0.0468, -0.259), sprint = Vector3(0.06, -0.16, -0.29), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.003, 0.025), kick_rot = 3.5,
				arms = "res://assets/viewmodels/arms/arms_smg.glb",
			},
			tp = {grip = Vector3(0.0, -0.051, 0.135), left = Vector3(-0.03, -0.035, -0.084)},
		},
		slots = {
			handguard = {accepts = ["handguard_mp5"], required = true, default = "handguard_mp5_slim"},
			stock = {accepts = ["stock_mp5"], required = true, default = "stock_mp5_a2"},
			# The welded notches on the receiver top take a claw mount (and an optic on it).
			mount = {accepts = ["mount_mp5"]},
			# Three lugs behind the muzzle: a quick-detach can slides over them, its back
			# just ahead of the front sight block. bare_z: the end of the barrel.
			muzzle = {accepts = ["muzzle_mp5"], at = Vector3(0.0, 0.0, -0.192), bare_z = -0.226},
			magazine = {accepts = ["mp5_9mm"], magazine = true},
		},
	},
	"r700": {
		name = "Remington 700 SPS Tactical", kind = "rifle", slot = "primary", caliber = ".308 Win", action = "bolt", modes = ["bolt"], rpm = 0,
		barrel_in = 20.0, weight = 3.4, size = Vector2i(6, 2), ergo = 36, recoil = 1.0, moa = 0.75,
		irons = false,       # no sights of its own: a scope goes on the rail
		scene = "res://assets/weapons/r700/r700.glb", sound = "shot_308", value = 950,
		description = ".308 bolt-action rifle: 20 in heavy barrel, overmoulded stock, 4 + 1 in the internal box, a Picatinny base for a scope (no iron sights). Works the bolt when you let go of the trigger; X loads rounds one at a time.",
		rig = {
			anim = "bolt", travel = 0.084, cycle = 1.0, reload = 0.55, reload_empty = 0.45, bolt_lift = 60.0,
			# The knob and where the right hand holds the grip (gun space), for working the bolt.
			knob = Vector3(0.045, -0.0355, 0.1392), grip_hand = Vector3(0.022, -0.062, 0.205),
			mag_axis = Vector3.ZERO, mag_drop = 0.0,
			zero_m = 91.44, zero_ammo = "308_2_m118lr", casing = Vector2(0.006, 0.0513), flash = 0.2,
			recoil_k = 0.42, view_kick = 0.09, bloom = 0.6, sight_hold = 0.004, hip_spread = 2.2, auto_climb = 1.0,
			view = {
				hip = Vector3(0.12, -0.13, -0.33), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.045, -0.28), sprint = Vector3(0.06, -0.16, -0.32), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.03, 0.04, -0.02), reload_rot = Vector3(4.0, 8.0, -26.0), kick_pos = Vector3(0.0, 0.006, 0.06), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_bolt.glb",
			},
			tp = {grip = Vector3(0.0, -0.071, 0.207), left = Vector3(-0.03, -0.045, -0.16)},
		},
		slots = {
			# One-piece Picatinny base on the receiver (rail top 27 mm over the bore).
			optic = {accepts = ["optic"], at = Vector3(0.0, 0.0272, 0.050)},
			magazine = {accepts = ["box_r700"], magazine = true, required = true, default = "box_r700"},
		},
	},
	"k98k": {
		name = "Karabiner 98k", kind = "rifle", slot = "primary", caliber = "7.92x57 Mauser", action = "bolt", modes = ["bolt"], rpm = 0,
		barrel_in = 23.6, weight = 3.9, size = Vector2i(6, 2), ergo = 38, recoil = 1.0, moa = 2.0,
		iron_zoom = 3.75,    # aimed, the view closes in 3.75x (the other guns' irons: 1.5x): the user's sight picture
		scene = "res://assets/weapons/k98/k98.glb", sound = "shot_308", value = 1500,
		description = "The German Army's bolt-action rifle from 1935 to 1945: walnut stock with a semi-pistol grip, 23.6 in barrel, 7.92x57 Mauser. Five rounds in the box inside the stock: with the bolt open and the box empty, X pushes five of one load in at once off a stripper clip, otherwise a round at a time. The bolt turns a quarter turn up and comes back when you let go of the trigger. A V notch on a tangent rear sight and a hooded post at the muzzle, 20.7 in apart. 8.6 lb empty.",
		rig = {
			anim = "bolt", travel = 0.095, cycle = 1.1, reload = 0.55, reload_empty = 0.45, bolt_lift = 90.0,
			# stripper: rounds a clip pushes into the empty box at once, stripper_time: seconds it takes.
			stripper = 5, stripper_time = 1.5,
			# The knob and where the right hand holds the wrist (gun space), for working the bolt.
			knob = Vector3(0.043, -0.0305, 0.1547), grip_hand = Vector3(0.022, -0.058, 0.215),
			mag_axis = Vector3.ZERO, mag_drop = 0.0,
			zero_m = 100.0, zero_ammo = "792_1_ss", casing = Vector2(0.006, 0.057), flash = 0.22,
			recoil_k = 0.5, view_kick = 0.13, bloom = 0.6, sight_hold = 0.05, hip_spread = 2.2, auto_climb = 1.0,
			view = {
				# The eye 2.8 in behind the cocking piece, at 3.75x (the user's sight picture): the
				# back of the bolt and the safety wing fill the bottom, the notch and the hooded post above.
				hip = Vector3(0.12, -0.14, -0.3), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0209, -0.275), sprint = Vector3(0.06, -0.16, -0.3), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.03, 0.04, -0.02), reload_rot = Vector3(4.0, 8.0, -26.0), kick_pos = Vector3(0.0, 0.006, 0.06), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_k98.glb",
			},
			tp = {pos = Vector3(0.08, -0.12, -0.36), grip = Vector3(0.0, -0.065, 0.215), right = Vector3(0.018, -0.07, 0.25), left = Vector3(-0.03, -0.03, -0.22)},
		},
		slots = {
			magazine = {accepts = ["box_k98"], magazine = true, required = true, default = "box_k98"},
		},
	},
	"mac10": {
		name = "Ingram MAC-10", kind = "pistol", slot = "sidearm", caliber = ".45 ACP", action = "auto", modes = ["semi", "auto"], rpm = 1090,
		barrel_in = 5.75, weight = 2.54, size = Vector2i(2, 2), ergo = 46, recoil = 1.0, moa = 6.0,
		# (2.84 kg empty with the wire stock, 0.30 of it)
		scene = "res://assets/weapons/mac10/mac10.glb", sound = "shot_45", value = 1400,
		description = ".45 ACP machine pistol: fires from an open bolt, about 1,100 rounds a minute, 30-round magazine through the grip, 5.75 in threaded barrel. Peep and post sights 7.6 in apart. The wire stock folds over the top: open the gun (Y) and press Y on the stock to pull it out - steadier and less kick, but longer. Hold Y for semi / auto.",
		rig = {
			# open_bolt: the bolt rests back (cocked) and runs forward to fire; it stays
			# forward when the magazine runs dry (charge it after the reload).
			anim = "rifle", open_bolt = true, travel = 0.075, cycle = 0.055, reload = 2.2, reload_empty = 2.9, mag_axis = Vector3(0.0, -1.0, 0.0),
			mag_drop = 0.2, zero_m = 22.86, zero_ammo = "45_1_fmj230", casing = Vector2(0.006, 0.023), flash = 0.1,
			recoil_k = 0.46, view_kick = 0.14, bloom = 0.3, sight_hold = 0.09, hip_spread = 1.5, auto_climb = 1.0,
			view = {
				# Stock folded: held out in both hands, the eye 12 in behind the peep.
				hip = Vector3(0.1, -0.125, -0.4), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.035, -0.403), sprint = Vector3(0.05, -0.15, -0.26), sprint_rot = Vector3(-30.0, 30.0, 12.0),
				reload_pos = Vector3(-0.04, 0.05, -0.04), reload_rot = Vector3(10.0, 10.0, -34.0), kick_pos = Vector3(0.0, 0.008, 0.045), kick_rot = 8.0,
				arms = "res://assets/viewmodels/arms/arms_mac10.glb",
			},
			tp = {grip = Vector3(0.0, -0.06, 0.04), left = Vector3(-0.03, -0.035, -0.07)},
		},
		slots = {
			stock = {accepts = ["stock_mac10"], default = "stock_mac10"},
			# The thread ahead of the front plate takes the can. bare_z: the end of the barrel.
			muzzle = {accepts = ["muzzle_mac10"], at = Vector3(0.0, 0.0, -0.1039), bare_z = -0.1463},
			strap = {accepts = ["strap_mac10"]},
			mount = {accepts = ["mount_mac10"]},
			magazine = {accepts = ["mac10_45"], magazine = true},
		},
	},
	"aug_a1": {
		name = "Steyr AUG A1", kind = "rifle", slot = "primary", caliber = "5.56 NATO", action = "auto", modes = ["semi", "auto"], rpm = 680,
		barrel_in = 20.0, weight = 3.6, size = Vector2i(5, 2), ergo = 50, recoil = 0.9, moa = 1.4, irons = false,
		scene = "res://assets/weapons/aug/aug.glb", sound = "shot_556", value = 2400,
		description = "Austrian bullpup: the 20 in barrel in a gun as short as a carbine, the action behind the grip. Green polymer stock, folding front grip, a 1.5x scope built into the carrying handle (black ring reticle: a man fits inside the ring at 300 m). Translucent 30- and 42-round magazines of its own. Hold Y for semi / auto.",
		rig = {
			anim = "rifle", travel = 0.09, cycle = 0.088, reload = 2.6, reload_empty = 3.0, mag_axis = Vector3(0.0, -0.988, 0.154),
			mag_drop = 0.28, zero_m = 45.72, zero_ammo = "556_1_m193", casing = Vector2(0.0048, 0.045), flash = 0.14,
			recoil_k = 0.38, view_kick = 0.11, bloom = 0.2, sight_hold = 0.06, hip_spread = 1.2, auto_climb = 0.8,
			view = {
				hip = Vector3(0.13, -0.2, -0.3), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0725, -0.2673), sprint = Vector3(0.06, -0.16, -0.291), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.004, 0.035), kick_rot = 5.0,
				arms = "res://assets/viewmodels/arms/arms_aug.glb",
			},
			tp = {grip = Vector3(0.0, -0.078, 0.156), left = Vector3(-0.03, -0.046, -0.116)},
		},
		slots = {
			magazine = {accepts = ["aug_556"], magazine = true},
			# The scope is part of the receiver: it can only be swapped for another A1 scope, at a bench.
			scope = {accepts = ["scope_aug"], required = true, default = "scope_aug", at = Vector3(0.0, 0.0725, 0.1973)},
		},
	},
	"m14": {
		name = "M14", kind = "rifle", slot = "primary", caliber = ".308 Win", action = "auto", modes = ["semi", "auto"], rpm = 700,
		barrel_in = 22.0, weight = 4.1, size = Vector2i(6, 2), ergo = 42, recoil = 1.0, moa = 1.8,
		scene = "res://assets/weapons/m14/m14.glb", sound = "shot_308", value = 2600,
		description = "7.62x51mm NATO battle rifle (it fires the same .308 loads as the bolt gun): walnut stock, 22 in barrel, gas operated, 20-round box magazine, aperture rear sight and a post on the flash suppressor, 25 in apart. Hard to hold on full auto. Hold Y for semi / auto. No rail: no optic.",
		rig = {
			anim = "rifle", travel = 0.075, cycle = 0.086, reload = 2.6, reload_empty = 3.1, mag_axis = Vector3(0.0, -1.0, 0.0),
			mag_drop = 0.3, zero_m = 91.44, zero_ammo = "308_1_m80", casing = Vector2(0.006, 0.0513), flash = 0.2,
			recoil_k = 0.55, view_kick = 0.17, bloom = 0.3, sight_hold = 0.06, hip_spread = 1.4, auto_climb = 1.5,
			view = {
				hip = Vector3(0.12, -0.145, -0.3), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0330, -0.2947), sprint = Vector3(0.06, -0.16, -0.3), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.005, 0.05), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_m14.glb",
			},
			tp = {grip = Vector3(0.0, -0.07, 0.27), left = Vector3(-0.03, -0.03, -0.12)},
		},
		slots = {
			magazine = {accepts = ["m14_762"], magazine = true},
		},
	},
	"fal": {
		name = "FN FAL", kind = "rifle", slot = "primary", caliber = ".308 Win", action = "auto", modes = ["semi", "auto"], rpm = 650,
		barrel_in = 21.0, weight = 4.18, size = Vector2i(6, 2), ergo = 40, recoil = 1.05, moa = 2.0,   # 4.25 kg with its flash hider
		scene = "res://assets/weapons/fal/fal.glb", sound = "shot_308", value = 2800,
		description = "FN's 7.62x51mm NATO battle rifle, \"the right arm of the free world\": a 21 in barrel, gas operated with an adjustable regulator, a fixed polymer stock and handguard, 20-round steel box magazines of its own. An aperture between protective ears at the back, a post between ears up front, 22.3 in apart. Fires the same .308 loads as the M14. Semi / auto at about 650 rounds a minute: a handful on full auto. Hold Y for semi / auto. 9.4 lb.",
		rig = {
			anim = "rifle", travel = 0.1, cycle = 0.08, reload = 2.5, reload_empty = 3.0, mag_axis = Vector3(0.0, -1.0, 0.0),
			mag_drop = 0.3, zero_m = 91.44, zero_ammo = "308_1_m80", casing = Vector2(0.006, 0.0513), flash = 0.2,
			recoil_k = 0.55, view_kick = 0.17, bloom = 0.3, sight_hold = 0.06, hip_spread = 1.4, auto_climb = 1.6,
			view = {
				# The eye 3.1 in behind the aperture (the sight picture: the front sight's ears fill 0.7 of the hole).
				hip = Vector3(0.12, -0.14, -0.3), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.046, -0.2927), sprint = Vector3(0.06, -0.16, -0.3), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.005, 0.05), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_fal.glb",
			},
			tp = {grip = Vector3(0.0, -0.065, 0.17), left = Vector3(-0.03, -0.03, -0.24)},
		},
		slots = {
			# Its own thread: the flash hider is modelled from the shoulder.
			muzzle = {accepts = ["muzzle_fal"], default = "fh_fal", at = Vector3(0.0, 0.0, -0.5184), bare_z = -0.5334},
			magazine = {accepts = ["fal_762"], magazine = true},
		},
	},
	"garand": {
		name = "M1 Garand", kind = "rifle", slot = "primary", caliber = ".30-06", action = "semi", modes = ["semi"], rpm = 0,
		barrel_in = 24.0, weight = 4.31, size = Vector2i(6, 2), ergo = 40, recoil = 1.0, moa = 2.2,
		scene = "res://assets/weapons/garand/garand.glb", sound = "shot_308", value = 2400,
		description = ".30-06 semi-automatic service rifle of WWII and Korea: walnut stock, 24 in barrel, gas operated. Feeds from an 8-round en-bloc clip pushed down into the top of the action: the bolt slams home on its own, and after the 8th shot the empty clip flies out with its \"ping\" and the bolt stays open for the next. X with a part-used clip in pops it out (you catch the round from the chamber). Aperture rear sight between protective ears, a post with ears in front, 27.5 in apart. 9.5 lb empty.",
		rig = {
			# enbloc: the clip ejects after the last round (rig.clip_scene flies out) and loads from the top.
			anim = "rifle", enbloc = true, clip_scene = "res://assets/weapons/garand/garand_clip_empty.glb",
			travel = 0.095, cycle = 0.09, reload = 3.2, reload_empty = 2.2, mag_axis = Vector3(0.0, 1.0, 0.0),
			mag_drop = 0.14, zero_m = 91.44, zero_ammo = "3006_1_m2ball", casing = Vector2(0.006, 0.0633), flash = 0.22,
			recoil_k = 0.55, view_kick = 0.18, bloom = 0.32, sight_hold = 0.06, hip_spread = 1.4, auto_climb = 1.0,
			view = {
				# The eye 3.5 in behind the aperture.
				hip = Vector3(0.12, -0.145, -0.3), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.031, -0.2326), sprint = Vector3(0.06, -0.16, -0.3), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.04, 0.04, -0.06), reload_rot = Vector3(4.0, 14.0, -30.0), kick_pos = Vector3(0.0, 0.005, 0.05), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_garand.glb",
			},
			tp = {grip = Vector3(0.0, -0.07, 0.21), left = Vector3(-0.03, -0.03, -0.22)},
		},
		slots = {
			magazine = {accepts = ["garand_clip"], magazine = true},
		},
	},
	"stg44": {
		name = "StG 44", kind = "rifle", slot = "primary", caliber = "7.92x33 Kurz", action = "auto", modes = ["semi", "auto"], rpm = 550,
		barrel_in = 16.5, weight = 4.6, size = Vector2i(5, 2), ergo = 40, recoil = 0.9, moa = 3.5,
		scene = "res://assets/weapons/stg44/stg44.glb", sound = "shot_762", value = 2800,
		description = "The first assault rifle (1944): an intermediate 7.92x33 Kurz round, a stamped steel receiver, wood butt and pistol grip, a gas piston over the 16.5 in barrel and 30-round curved magazines. A slow, controllable 550 rounds a minute. The sights sit high (2.2 in over the bore): a tangent rear sight with a V notch and a hooded post. Heavy: 10.1 lb empty. Hold Y for semi / auto.",
		rig = {
			anim = "rifle", travel = 0.072, cycle = 0.109, reload = 2.6, reload_empty = 3.1, mag_axis = Vector3(0.0, -0.985, -0.17),
			mag_drop = 0.3, zero_m = 91.44, zero_ammo = "792k_1_pp43", casing = Vector2(0.0059, 0.033), flash = 0.15,
			recoil_k = 0.45, view_kick = 0.13, bloom = 0.24, sight_hold = 0.06, hip_spread = 1.3, auto_climb = 0.8,
			view = {
				# The eye 10.6 in behind the notch, over the butt's comb (the high sight line).
				hip = Vector3(0.12, -0.16, -0.3), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.056, -0.33), sprint = Vector3(0.06, -0.17, -0.3), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.004, 0.04), kick_rot = 5.0,
				arms = "res://assets/viewmodels/arms/arms_stg44.glb",
			},
			tp = {grip = Vector3(0.0, -0.08, 0.17), left = Vector3(-0.03, -0.02, -0.08)},
		},
		slots = {
			magazine = {accepts = ["stg44_792"], magazine = true},
		},
	},
	"thompson": {
		name = "Thompson M1A1", kind = "smg", slot = "primary", caliber = ".45 ACP", action = "auto", modes = ["semi", "auto"], rpm = 700,
		barrel_in = 10.5, weight = 4.74, size = Vector2i(5, 2), ergo = 40, recoil = 1.0, moa = 5.0,
		scene = "res://assets/weapons/thompson/thompson.glb", sound = "shot_45", value = 2100,
		description = ".45 ACP submachine gun: wood stock, pistol grip and forend, fires from an open bolt about 700 rounds a minute. Slotted 10.5 in barrel, 30-round stick magazine (a 20-round one fits too), hooded peep rear sight. Heavy: 10.5 lb empty. Hold Y for semi / auto.",
		rig = {
			# open_bolt: the bolt rests back (cocked) and runs forward to fire.
			anim = "rifle", open_bolt = true, travel = 0.075, cycle = 0.085, reload = 2.5, reload_empty = 3.2, mag_axis = Vector3(0.0, -1.0, 0.0),
			mag_drop = 0.26, zero_m = 22.86, zero_ammo = "45_1_fmj230", casing = Vector2(0.006, 0.023), flash = 0.12,
			recoil_k = 0.4, view_kick = 0.12, bloom = 0.22, sight_hold = 0.07, hip_spread = 1.3, auto_climb = 0.75,
			view = {
				hip = Vector3(0.12, -0.14, -0.4), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0288, -0.5021), sprint = Vector3(0.06, -0.16, -0.3), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.004, 0.04), kick_rot = 5.0,
				arms = "res://assets/viewmodels/arms/arms_thompson.glb",
			},
			tp = {grip = Vector3(0.0, -0.06, 0.1), left = Vector3(-0.03, -0.04, -0.05)},
		},
		slots = {
			magazine = {accepts = ["thompson_45"], magazine = true},
		},
	},
	"ump45": {
		name = "HK UMP45", kind = "smg", slot = "primary", caliber = ".45 ACP", action = "auto", modes = ["semi", "auto"], rpm = 600,
		barrel_in = 7.87, weight = 2.08, size = Vector2i(3, 2), ergo = 58, recoil = 0.7, moa = 4.0,
		# (2.3 kg empty with the stock, 0.22 of it: HK's figure)
		scene = "res://assets/weapons/ump45/ump45.glb", sound = "shot_45", value = 1700,
		description = "HK's polymer .45 submachine gun: straight blowback from a closed bolt, 600 rounds a minute, 25-round magazine, 7.9 in threaded barrel. A rail on top for an optic, one underneath for a foregrip and one each side up front for a light. The skeleton stock folds to the right: open the gun (Y) and press Y on the stock. Hold Y for semi / auto.",
		rig = {
			anim = "rifle", travel = 0.07, cycle = 0.1, reload = 2.5, reload_empty = 3.2, mag_axis = Vector3(0.0, -0.946, -0.324),
			mag_drop = 0.22, zero_m = 22.86, zero_ammo = "45_1_fmj230", casing = Vector2(0.006, 0.023), flash = 0.1,
			recoil_k = 0.36, view_kick = 0.09, bloom = 0.2, sight_hold = 0.06, hip_spread = 1.1, auto_climb = 0.75,
			view = {
				# Stock folded: held out in both hands, the eye 10 in behind the aperture.
				hip = Vector3(0.1, -0.13, -0.38), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0621, -0.428), sprint = Vector3(0.05, -0.15, -0.28), sprint_rot = Vector3(-28.0, 32.0, 12.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.006, 0.04), kick_rot = 6.0,
				arms = "res://assets/viewmodels/arms/arms_ump45.glb",
			},
			tp = {grip = Vector3(0.0, -0.052, 0.141), left = Vector3(-0.03, -0.03, -0.076)},
		},
		slots = {
			stock = {accepts = ["stock_ump"], default = "stock_ump"},
			# The thread on the barrel: the can screws on up to the collar. bare_z: the thread's end.
			muzzle = {accepts = ["muzzle_ump"], at = Vector3(0.0, 0.0, -0.1765), bare_z = -0.1996},
			# The receiver's own rails: on top (an optic, ahead of the rear sight), underneath
			# (a foregrip) and up front on the right (a light; roll turns the part onto its side).
			optic = {accepts = ["optic"], at = Vector3(0.0, 0.0535, 0.080)},
			underrail = {accepts = ["foregrip"], at = Vector3(0.0, -0.031, -0.1205)},
			tactical = {accepts = ["tactical_rail"], at = Vector3(0.0255, 0.0018, -0.0767), roll = PI / 2.0},
			magazine = {accepts = ["ump_45"], magazine = true},
		},
	},
	"mp40": {
		name = "MP40", kind = "smg", slot = "primary", caliber = "9x19mm", action = "auto", modes = ["auto"], rpm = 550,
		barrel_in = 9.87, weight = 3.57, size = Vector2i(4, 2), ergo = 48, recoil = 0.6, moa = 4.5,
		scene = "res://assets/weapons/mp40/mp40.glb", sound = "shot_9mm", value = 1900,
		description = "The German 9mm submachine gun of 1940: steel tube receiver, bakelite frame and grip, fires from an open bolt a slow, steady 550 rounds a minute - full auto only. 32-round stick magazine, 9.9 in barrel with a rest hook under it, hooded front post and a flip rear sight. The stock folds under: open the gun (Y) and press Y on the stock. 8.75 lb empty.",
		rig = {
			# open_bolt: the bolt rests back (cocked) and runs forward to fire.
			anim = "rifle", open_bolt = true, travel = 0.095, cycle = 0.109, reload = 2.6, reload_empty = 3.3, mag_axis = Vector3(0.0, -1.0, 0.0),
			mag_drop = 0.3, zero_m = 91.44, zero_ammo = "9_1_fmj124", casing = Vector2(0.00495, 0.0192), flash = 0.1,
			recoil_k = 0.3, view_kick = 0.08, bloom = 0.17, sight_hold = 0.06, hip_spread = 1.2, auto_climb = 0.5,
			view = {
				# Stock folded: held out, the eye 14 in behind the rear notch (6 in behind the hinge plate).
				hip = Vector3(0.1, -0.13, -0.38), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0291, -0.5492), sprint = Vector3(0.05, -0.15, -0.28), sprint_rot = Vector3(-28.0, 32.0, 12.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.004, 0.035), kick_rot = 4.0,
				arms = "res://assets/viewmodels/arms/arms_mp40.glb",
			},
			tp = {grip = Vector3(0.0, -0.06, 0.14), left = Vector3(-0.03, -0.05, -0.05)},
		},
		slots = {
			stock = {accepts = ["stock_mp40"], default = "stock_mp40"},
			magazine = {accepts = ["mp40_9mm"], magazine = true},
		},
	},
	"ppsh41": {
		name = "PPSh-41", kind = "smg", slot = "primary", caliber = "7.62x25 Tokarev", action = "auto", modes = ["semi", "auto"], rpm = 1000,
		barrel_in = 10.6, weight = 3.63, size = Vector2i(5, 2), ergo = 46, recoil = 0.7, moa = 4.5,
		scene = "res://assets/weapons/ppsh/ppsh.glb", sound = "shot_762t", value = 1700,
		enemy_spares = "mag_ppsh_35",   # a hostile's drum is in the gun, the boxes in the pouches
		description = "Shpagin's 1941 submachine gun: stamped steel, a birch stock, a slotted barrel jacket ending in a slanted compensator that holds the muzzle down. Fires the hot little 7.62x25 Tokarev from an open bolt at about 1,000 rounds a minute: the 71-round drum goes in four seconds. Takes the drum (slow to reload) and the curved 35-round box. A fire selector in front of the trigger (hold Y), a flip rear notch and a hooded post. 8 lb empty.",
		rig = {
			# open_bolt: the bolt rests back (cocked) and runs forward to fire.
			anim = "rifle", open_bolt = true, travel = 0.08, cycle = 0.06, reload = 3.2, reload_empty = 3.8, mag_axis = Vector3(0.0, -1.0, 0.0),
			mag_drop = 0.3, zero_m = 91.44, zero_ammo = "762t_2_fmj86", casing = Vector2(0.0049, 0.025), flash = 0.12,
			recoil_k = 0.4, view_kick = 0.1, bloom = 0.35, sight_hold = 0.08, hip_spread = 1.4, auto_climb = 1.1,
			# Which piece of the model's Magazine shows for which magazine.
			mag_models = {mag_ppsh_71 = "MagDrum", mag_ppsh_35 = "MagStick"},
			view = {
				# The eye 5.5 in behind the rear notch, on the stock's comb (the sight picture).
				hip = Vector3(0.11, -0.13, -0.29), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.031, -0.2884), sprint = Vector3(0.05, -0.15, -0.28), sprint_rot = Vector3(-28.0, 32.0, 12.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.004, 0.04), kick_rot = 4.5,
				arms = "res://assets/viewmodels/arms/arms_ppsh.glb",
			},
			tp = {grip = Vector3(0.0, -0.06, 0.24), left = Vector3(-0.03, -0.03, -0.05)},
		},
		slots = {
			magazine = {accepts = ["ppsh_762t"], magazine = true},
		},
	},
	# --- Movie classics and modern oddballs (their builders: tools/blender/fun_kit.py and <gun>_build.py).
	"deagle": {
		name = "Desert Eagle .50 AE", short = "Deagle", kind = "pistol", slot = "sidearm", caliber = ".50 AE", action = "semi", modes = ["semi"], rpm = 0,
		barrel_in = 6.0, weight = 1.83, size = Vector2i(3, 2), ergo = 34, recoil = 0.78, moa = 2.5,   # gas-operated and 4 lb: it soaks up some of the .50
		scene = "res://assets/weapons/deagle/deagle.glb", sound = "shot_50ae", value = 3400,
		description = "Magnum Research's hand cannon in .50 Action Express, in brushed stainless: gas-operated like a rifle, a fixed 6 in barrel with a ported brake at the muzzle and a rail along the top, 10.75 in long and 4 lb 6 oz empty. Seven rounds in a single-stack magazine. More energy than any other pistol here; a slow second shot, a big flash, and it's a lot to carry in a holster.",
		rig = {
			anim = "pistol", travel = 0.05, cycle = 0.1, reload = 2.0, reload_empty = 2.6, mag_axis = Vector3(0.0, -0.994, 0.113),
			mag_drop = 0.17, zero_m = 22.86, zero_ammo = "50_1_jhp300", casing = Vector2(0.0069, 0.0326), flash = 0.2,
			recoil_k = 0.6, view_kick = 1.0 / 3.2, bloom = 0.65, sight_hold = 0.14, hip_spread = 1.9, auto_climb = 1.0,
			view = {
				hip = Vector3(0.078, -0.07, -0.25), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0221, -0.4317), sprint = Vector3(0.05, -0.15, -0.22), sprint_rot = Vector3(-38.0, 22.0, 12.0),
				reload_pos = Vector3(-0.02, 0.025, 0.03), reload_rot = Vector3(18.0, -10.0, 32.0), kick_pos = Vector3(0.0, 0.014, 0.06), kick_rot = 20.0,
				arms = "res://assets/viewmodels/arms/arms_deagle.glb",
			},
			tp = {grip = Vector3(0.0, -0.0859, 0.0585), left = Vector3(-0.035, -0.1209, 0.1035)},
		},
		slots = {
			magazine = {accepts = ["deagle_50"], magazine = true},
		},
	},
	"m29": {
		name = "S&W Model 29", short = "M29", kind = "pistol", slot = "sidearm", caliber = ".44 Magnum", action = "revolver", modes = ["semi"], rpm = 0,
		barrel_in = 6.5, weight = 1.36, size = Vector2i(3, 2), ergo = 46, recoil = 1.0, moa = 2.0,
		scene = "res://assets/weapons/m29/m29.glb", sound = "shot_44", value = 2900,
		description = "Smith & Wesson's N-frame .44 Magnum with the 6.5 in barrel, blued, red ramp front sight, walnut target grips: six shots, double action. Takes .44 Special too. Swing the cylinder out to reload: a speedloader, or a round at a time. Do you feel lucky?",
		rig = {
			anim = "revolver", travel = 0.0, cycle = 0.34, reload = 0.9, reload_empty = 0.8, speed_time = 0.75,
			crane_deg = 76.0, cyl_step = 60.0, hammer_cock = 40.0, da_interval = 0.34,
			mag_axis = Vector3(0.0, -1.0, 0.0), mag_drop = 0.0, zero_m = 22.86, zero_ammo = "44_1_jhp240",
			casing = Vector2(0.0058, 0.0326), flash = 0.18,
			recoil_k = 0.66, view_kick = 1.0 / 3.0, bloom = 0.6, sight_hold = 0.11, hip_spread = 1.8, auto_climb = 1.0,
			view = {
				hip = Vector3(0.075, -0.065, -0.25), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0187, -0.3663), sprint = Vector3(0.05, -0.15, -0.22), sprint_rot = Vector3(-38.0, 22.0, 12.0),
				reload_pos = Vector3(-0.07, 0.05, 0.05), reload_rot = Vector3(60.0, 45.0, -20.0), kick_pos = Vector3(0.0, 0.014, 0.06), kick_rot = 22.0,
				arms = "res://assets/viewmodels/arms/arms_m29.glb",
			},
			tp = {grip = Vector3(0.0, -0.106, 0.0544), left = Vector3(-0.035, -0.141, 0.0994)},
		},
		slots = {
			magazine = {accepts = ["cyl_m29"], magazine = true, required = true, default = "cyl_m29"},
		},
	},
	"uzi": {
		name = "IMI Uzi", short = "Uzi", kind = "smg", slot = "primary", caliber = "9x19mm", action = "auto", modes = ["semi", "auto"], rpm = 600,
		barrel_in = 10.2, weight = 3.2, size = Vector2i(3, 2), ergo = 46, recoil = 0.78, moa = 4.5,
		# (3.5 kg empty with the folding stock, 0.3 of it: IMI's figure)
		scene = "res://assets/weapons/uzi/uzi.glb", sound = "shot_9mm", value = 1500,
		description = "Israeli 9mm submachine gun: a pressed-steel box with the bolt wrapped round the barrel, fires from an open bolt 600 rounds a minute, the 32-round magazine up through the grip so your hands find each other in the dark. 10.2 in barrel, grip safety. The steel stock folds under: open the gun (Y) and press Y on the stock to swing it out - steadier and less kick, but longer. Hold Y for semi / auto.",
		rig = {
			# open_bolt: the bolt rests back (cocked) and runs forward to fire; the cocking knob rides in the slot on top.
			anim = "rifle", open_bolt = true, travel = 0.07, cycle = 0.1, reload = 2.3, reload_empty = 3.0, mag_axis = Vector3(0.0, -1.0, 0.0),
			mag_drop = 0.3, zero_m = 45.72, zero_ammo = "9_1_fmj124", casing = Vector2(0.00495, 0.0192), flash = 0.1,
			recoil_k = 0.32, view_kick = 0.085, bloom = 0.2, sight_hold = 0.065, hip_spread = 1.2, auto_climb = 0.6,
			view = {
				hip = Vector3(0.1, -0.13, -0.36), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0622, -0.4342), sprint = Vector3(0.05, -0.15, -0.28), sprint_rot = Vector3(-28.0, 32.0, 12.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.005, 0.04), kick_rot = 5.0,
				arms = "res://assets/viewmodels/arms/arms_uzi.glb",
			},
			tp = {grip = Vector3(0.0, -0.0181, 0.0508), left = Vector3(-0.03, -0.0342, -0.0864)},
		},
		slots = {
			stock = {accepts = ["stock_uzi"], default = "stock_uzi"},
			magazine = {accepts = ["uzi_9mm"], magazine = true},
		},
	},
	"tec9": {
		name = "Intratec TEC-9", short = "TEC-9", kind = "pistol", slot = "sidearm", caliber = "9x19mm", action = "auto", modes = ["semi", "auto"], rpm = 850,
		barrel_in = 5.0, weight = 1.3, size = Vector2i(3, 2), ergo = 40, recoil = 1.0, moa = 6.5,
		scene = "res://assets/weapons/tec9/tec9.glb", sound = "shot_9mm", value = 850,
		description = "A cheap 9mm pistol the size of a small submachine gun: a steel tube on a plastic frame, the ventilated shroud round its 5 in barrel, a 32-round magazine ahead of the trigger guard. No stock and nowhere good to put your other hand but the magazine. Sold as a semi-auto; somebody has been inside this one with a file, and it runs about 850 a minute. Hold Y for semi / auto.",
		rig = {
			anim = "rifle", travel = 0.055, cycle = 0.07, reload = 2.3, reload_empty = 3.0, mag_axis = Vector3(0.0, -1.0, 0.0),
			mag_drop = 0.26, zero_m = 22.86, zero_ammo = "9_1_fmj124", casing = Vector2(0.00495, 0.0192), flash = 0.1,
			recoil_k = 0.5, view_kick = 0.15, bloom = 0.34, sight_hold = 0.1, hip_spread = 1.6, auto_climb = 1.1,
			view = {
				hip = Vector3(0.1, -0.11, -0.4), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0259, -0.4644), sprint = Vector3(0.05, -0.15, -0.26), sprint_rot = Vector3(-30.0, 30.0, 12.0),
				reload_pos = Vector3(-0.04, 0.05, -0.04), reload_rot = Vector3(10.0, 10.0, -34.0), kick_pos = Vector3(0.0, 0.008, 0.045), kick_rot = 8.0,
				arms = "res://assets/viewmodels/arms/arms_tec9.glb",
			},
			tp = {grip = Vector3(0.0, -0.0224, 0.0994), left = Vector3(-0.03, -0.1249, 0.0265)},
		},
		slots = {
			magazine = {accepts = ["tec9_9mm"], magazine = true},
		},
	},
	"mp7": {
		name = "HK MP7A1", short = "MP7", kind = "smg", slot = "primary", caliber = "4.6x30mm", action = "auto", modes = ["semi", "auto"], rpm = 950,
		barrel_in = 7.1, weight = 1.7, size = Vector2i(3, 2), ergo = 66, recoil = 0.85, moa = 3.0,
		# (1.9 kg empty with the stock, 0.2 of it: HK's figure)
		scene = "res://assets/weapons/mp7/mp7.glb", sound = "shot_46", value = 2700,
		description = "HK's personal defence weapon in 4.6x30mm: a gas-operated rifle action in a gun you could holster, 950 rounds a minute of small, fast, steel-cored bullets that go through soft armour. 40-round magazine up through the grip, folding foregrip, flip-up sights on a full-length rail (an optic fits). The stock slides out: open the gun (Y) and press Y on it. Very light kick. Hold Y for semi / auto.",
		rig = {
			anim = "rifle", travel = 0.06, cycle = 0.063, reload = 2.3, reload_empty = 2.9, mag_axis = Vector3(0.0, -0.9744, -0.225),
			mag_drop = 0.24, zero_m = 45.72, zero_ammo = "46_1_dm11", casing = Vector2(0.004, 0.0305), flash = 0.09,
			recoil_k = 0.3, view_kick = 0.07, bloom = 0.16, sight_hold = 0.055, hip_spread = 1.0, auto_climb = 0.6,
			view = {
				hip = Vector3(0.1, -0.13, -0.36), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0734, -0.4163), sprint = Vector3(0.05, -0.15, -0.28), sprint_rot = Vector3(-28.0, 32.0, 12.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.004, 0.03), kick_rot = 4.0,
				arms = "res://assets/viewmodels/arms/arms_mp7.glb",
			},
			tp = {grip = Vector3(0.0, -0.0279, 0.0643), left = Vector3(-0.03, -0.0757, -0.0887)},
		},
		slots = {
			stock = {accepts = ["stock_mp7"], default = "stock_mp7"},
			# The rail on top: an optic rides between the flip-up sights.
			optic = {accepts = ["optic"], at = Vector3(0.0, 0.0478, 0.05)},
			magazine = {accepts = ["mp7_46"], magazine = true},
		},
	},
	"vector": {
		name = "KRISS Vector", short = "Vector", kind = "smg", slot = "primary", caliber = ".45 ACP", action = "auto", modes = ["semi", "burst", "auto"], rpm = 1200,
		barrel_in = 5.5, weight = 2.4, size = Vector2i(3, 2), ergo = 56, recoil = 0.55, moa = 4.0,   # the Super V: the bolt goes down, not back
		# (2.7 kg empty with the stock, 0.3 of it)
		scene = "res://assets/weapons/vector/vector.glb", sound = "shot_45", value = 2900, enemy_mag = "mag_g21_25",
		description = "A .45 submachine gun built round a trick: the bolt drops down behind the magazine well instead of slamming straight back, and the barrel sits in line with your hand, so it hardly climbs at all - at 1,200 rounds a minute. 5.5 in barrel, Glock 21 magazines (13 rounds, or 25 with the extension), flip-up sights on a rail (an optic fits). The stock folds to the right: open the gun (Y) and press Y on it. Hold Y for semi / 2-round burst / auto.",
		rig = {
			anim = "rifle", travel = 0.05, cycle = 0.05, burst = 2, reload = 2.4, reload_empty = 3.0, mag_axis = Vector3(0.0, -0.940, 0.342),
			mag_drop = 0.22, zero_m = 22.86, zero_ammo = "45_1_fmj230", casing = Vector2(0.006, 0.023), flash = 0.1,
			mag_models = {mag_g21_25 = "Mag25", mag_g21 = "Mag13", mag_g30 = "Mag13"},
			recoil_k = 0.26, view_kick = 0.07, bloom = 0.2, sight_hold = 0.06, hip_spread = 1.1, auto_climb = 0.42,
			view = {
				hip = Vector3(0.1, -0.15, -0.34), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0786, -0.464), sprint = Vector3(0.05, -0.15, -0.28), sprint_rot = Vector3(-28.0, 32.0, 12.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.003, 0.03), kick_rot = 3.0,
				arms = "res://assets/viewmodels/arms/arms_vector.glb",
			},
			tp = {grip = Vector3(0.0, 0.0018, 0.1903), left = Vector3(-0.03, -0.0094, -0.0602)},
		},
		slots = {
			stock = {accepts = ["stock_vector"], default = "stock_vector"},
			optic = {accepts = ["optic"], at = Vector3(0.0, 0.0586, 0.08)},
			magazine = {accepts = ["glock_45"], magazine = true},
		},
	},
	"p90": {
		name = "FN P90", short = "P90", kind = "smg", slot = "primary", caliber = "5.7x28mm", action = "auto", modes = ["semi", "auto"], rpm = 900,
		barrel_in = 10.4, weight = 2.5, size = Vector2i(4, 2), ergo = 64, recoil = 0.8, moa = 3.0, irons = false,
		scene = "res://assets/weapons/p90/p90.glb", sound = "shot_57", value = 3100,
		description = "Belgian bullpup in 5.7x28mm, 19.7 in long with a 10.4 in barrel inside it: 900 rounds a minute of light, fast, pointed bullets, 50 of them in a clear magazine lying along the top. Both thumbs go through the stock; the empties fall out of the bottom, so it doesn't care which shoulder. A ring sight is built in (a circle and a dot, no magnification). Light kick. Hold Y for semi / auto.",
		rig = {
			anim = "rifle", travel = 0.06, cycle = 0.066, reload = 3.0, reload_empty = 3.5, mag_axis = Vector3(0.0, 0.6, 0.8),
			mag_drop = 0.2, zero_m = 45.72, zero_ammo = "57_1_ss190", casing = Vector2(0.004, 0.0288), flash = 0.1,
			recoil_k = 0.28, view_kick = 0.07, bloom = 0.16, sight_hold = 0.055, hip_spread = 0.95, auto_climb = 0.55,
			view = {
				hip = Vector3(0.12, -0.15, -0.12), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0846, 0.0153), sprint = Vector3(0.06, -0.16, -0.1), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.04, 0.02, -0.04), reload_rot = Vector3(4.0, 14.0, 30.0), kick_pos = Vector3(0.0, 0.004, 0.03), kick_rot = 4.0,
				arms = "res://assets/viewmodels/arms/arms_p90.glb",
			},
			tp = {grip = Vector3(0.0, -0.022, -0.1037), left = Vector3(-0.03, -0.0666, -0.1555)},
		},
		slots = {
			magazine = {accepts = ["p90_57"], magazine = true},
			# The ring sight is part of the gun: it can only be swapped for another one, at a bench.
			sight = {accepts = ["sight_p90"], required = true, default = "sight_p90", at = Vector3(0.0, 0.0846, -0.1053)},
		},
	},
	"famas": {
		name = "FAMAS F1", short = "FAMAS", kind = "rifle", slot = "primary", caliber = "5.56 NATO", action = "auto", modes = ["semi", "burst", "auto"], rpm = 950,
		barrel_in = 19.2, weight = 3.45, size = Vector2i(5, 2), ergo = 48, recoil = 0.92, moa = 2.0,
		scene = "res://assets/weapons/famas/famas.glb", sound = "shot_556", value = 2300,
		description = "The French bullpup, \"the bugle\": a 19.2 in barrel in a rifle under 30 in long, lever-delayed blowback at 950 rounds a minute - fast for a rifle. The sights sit in a trough along the top of the long carrying handle, the cocking handle under it; a bipod folds along the handguard. Its own straight 25-round magazines. Hold Y for semi / 3-round burst / auto.",
		rig = {
			anim = "rifle", travel = 0.08, cycle = 0.063, reload = 2.7, reload_empty = 3.1, mag_axis = Vector3(0.0, -1.0, 0.0),
			mag_drop = 0.26, zero_m = 45.72, zero_ammo = "556_1_m193", casing = Vector2(0.0048, 0.045), flash = 0.14,
			recoil_k = 0.4, view_kick = 0.11, bloom = 0.22, sight_hold = 0.06, hip_spread = 1.2, auto_climb = 0.85,
			view = {
				hip = Vector3(0.13, -0.17, -0.2), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.079, -0.0654), sprint = Vector3(0.06, -0.16, -0.2), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.05, 0.06, -0.05), reload_rot = Vector3(8.0, 12.0, -38.0), kick_pos = Vector3(0.0, 0.004, 0.035), kick_rot = 5.0,
				arms = "res://assets/viewmodels/arms/arms_famas.glb",
			},
			tp = {grip = Vector3(0.0, -0.0205, -0.0874), left = Vector3(-0.03, -0.0301, -0.261)},
		},
		slots = {
			magazine = {accepts = ["famas_556"], magazine = true},
		},
	},
	"m60": {
		name = "M60", short = "M60", kind = "rifle", slot = "primary", caliber = ".308 Win", action = "auto", modes = ["auto"], rpm = 550,
		barrel_in = 22.0, weight = 10.2, size = Vector2i(6, 2), ergo = 16, recoil = 0.5, moa = 3.5,   # 23 lb of gun under a .308
		scene = "res://assets/weapons/m60/m60.glb", sound = "shot_308", value = 6500,
		description = "\"The Pig\": the American 7.62mm machine gun. Belt-fed from a 100-round bandolier hung on its left side, fires from an open bolt a steady 550 rounds a minute, full auto only; 22 in barrel, 43.5 in long, 23 lb before the belt. It is slow to bring up and slower to reload (cover up, belt in the tray, cover down), and nothing else here keeps a doorway shut like it. Short bursts: it climbs.",
		rig = {
			# open_bolt: the bolt rests back and runs forward to fire. The \"magazine\" is the bandolier and its belt.
			anim = "rifle", open_bolt = true, travel = 0.12, cycle = 0.109, reload = 7.0, reload_empty = 8.0, mag_axis = Vector3(-0.7, -0.7, 0.0),
			mag_drop = 0.3, zero_m = 91.44, zero_ammo = "308_1_m80", casing = Vector2(0.006, 0.051), flash = 0.22,
			recoil_k = 0.3, view_kick = 0.085, bloom = 0.3, sight_hold = 0.11, hip_spread = 2.2, auto_climb = 0.6,
			view = {
				hip = Vector3(0.14, -0.16, -0.4), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0768, -0.3227), sprint = Vector3(0.07, -0.2, -0.36), sprint_rot = Vector3(-20.0, 38.0, 12.0),
				reload_pos = Vector3(-0.03, 0.04, -0.03), reload_rot = Vector3(10.0, 16.0, -30.0), kick_pos = Vector3(0.0, 0.004, 0.04), kick_rot = 4.0,
				arms = "res://assets/viewmodels/arms/arms_m60.glb",
			},
			tp = {grip = Vector3(0.0, -0.0421, 0.164), left = Vector3(-0.03, -0.0683, -0.0813)},
		},
		slots = {
			magazine = {accepts = ["m60_belt"], magazine = true},
		},
	},
	"spas12": {
		name = "Franchi SPAS-12", short = "SPAS-12", kind = "shotgun", slot = "primary", caliber = "12 gauge", action = "auto", modes = ["semi", "pump"], rpm = 0,
		barrel_in = 21.5, weight = 4.0, size = Vector2i(5, 2), ergo = 36, recoil = 0.85, moa = 3.5,
		# (4.4 kg empty with the folding stock, 0.4 of it: Franchi's figure)
		scene = "res://assets/weapons/spas12/spas12.glb", sound = "shot_12ga", value = 2700,
		description = "The Italian combat shotgun from every film of the eighties: 12 gauge, 21.5 in barrel under a heat shield, 8 + 1. It works two ways - gas-operated, a shot a pull, or pumped by hand: hold Y to switch (SEMI / PUMP). Ghost-ring rear sight, blade front. The steel stock with its hook folds over the top: open the gun (Y) and press Y on it to swing it out. X loads shells one at a time (any mix; the last one in comes out first). Heavy: 9.7 lb.",
		rig = {
			# autocycle: the gas works the bolt after every shot, unless the mode is \"pump\" (then the forend does, pump_cycle a stroke).
			anim = "pump", autocycle = true, travel = 0.09, cycle = 0.1, pump_cycle = 0.44, reload = 0.42, reload_empty = 0.3, mag_axis = Vector3.ZERO, mag_drop = 0.0,
			zero_m = 22.86, zero_ammo = "12_1_00buck", casing = Vector2(0.0105, 0.064), flash = 0.26,
			recoil_k = 0.34, view_kick = 0.07, bloom = 0.62, sight_hold = 0.1, hip_spread = 1.3, auto_climb = 1.0,
			view = {
				hip = Vector3(0.11, -0.1, -0.42), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0328, -0.4935), sprint = Vector3(0.06, -0.12, -0.36), sprint_rot = Vector3(-24.0, 40.0, 14.0),
				reload_pos = Vector3(-0.02, 0.025, 0.0), reload_rot = Vector3(6.0, 4.0, -24.0), kick_pos = Vector3(0.0, 0.007, 0.055), kick_rot = 7.0,
				arms = "res://assets/viewmodels/arms/arms_spas12.glb",
			},
			tp = {grip = Vector3(0.0, -0.065, 0.1735), left = Vector3(-0.03, -0.062, -0.2507)},
		},
		slots = {
			stock = {accepts = ["stock_spas"], default = "stock_spas"},
			magazine = {accepts = ["tube_spas"], magazine = true, required = true, default = "tube_spas"},
		},
	},
	"sawedoff": {
		name = "Sawed-off double barrel", short = "Sawed-off", kind = "shotgun", slot = "sidearm", caliber = "12 gauge", action = "revolver", modes = ["semi", "both"], rpm = 0,
		barrel_in = 12.5, weight = 2.2, size = Vector2i(3, 1), ergo = 44, recoil = 1.5, moa = 6.0,   # 5 lb and no stock: all of the kick
		scene = "res://assets/weapons/sawedoff/sawedoff.glb", sound = "shot_12ga", value = 500,
		description = "Somebody's side-by-side 12 gauge with the barrels cut to 12.5 in and the stock cut off behind the wrist, tape round what's left: 19.5 in long, it goes in a holster. Two shots - one a pull, or hold Y for BOTH and it empties both barrels at once. X breaks it open: the hulls come out and two more go in, one at a time (any mix). Short barrels throw a wide pattern and lose some speed. It kicks like a mule.",
		rig = {
			# break_action: handled like a two-chamber revolver - the chambers are its \"cylinder\", and it hinges open (crane_deg) to reload.
			anim = "revolver", break_action = true, travel = 0.0, cycle = 0.2, reload = 0.75, reload_empty = 0.7,
			crane_deg = -34.0, cyl_step = 0.0, da_interval = 0.14,
			mag_axis = Vector3(0.0, -1.0, 0.0), mag_drop = 0.0, zero_m = 13.72, zero_ammo = "12_1_00buck",
			casing = Vector2(0.0105, 0.064), flash = 0.3,
			recoil_k = 0.5, view_kick = 0.12, bloom = 0.8, sight_hold = 0.12, hip_spread = 1.6, auto_climb = 1.0,
			view = {
				hip = Vector3(0.09, -0.08, -0.3), hip_rot = Vector3(1.5, 2.5, -5.0),
				aim = Vector3(0.0, -0.0137, -0.3466), sprint = Vector3(0.05, -0.15, -0.22), sprint_rot = Vector3(-38.0, 22.0, 12.0),
				reload_pos = Vector3(-0.04, 0.03, 0.02), reload_rot = Vector3(24.0, 20.0, -24.0), kick_pos = Vector3(0.0, 0.012, 0.07), kick_rot = 16.0,
				arms = "res://assets/viewmodels/arms/arms_sawedoff.glb",
			},
			tp = {grip = Vector3(0.0, -0.0617, 0.0638), left = Vector3(-0.03, -0.0432, -0.1903)},
		},
		slots = {
			magazine = {accepts = ["chambers_sawedoff"], magazine = true, required = true, default = "chambers_sawedoff"},
		},
	},
	"kabar": {
		name = "USMC Ka-Bar", kind = "knife", slot = "melee", weight = 0.45, size = Vector2i(3, 1), ergo = 80, value = 80,
		scene = "res://assets/weapons/kabar/kabar.glb", description = "7 in clip-point fighting knife, with its leather sheath.",
		slots = {},
	},
}

const PARTS := {
	# --- 1911 barrels
	"barrel_1911_gi": {name = "1911 GI barrel, 5 in", type = "barrel_1911", weight = 0.15, barrel_in = 5.0, scene = "", size = Vector2i(2, 1),
		description = "The standard barrel. Not threaded."},
	"barrel_1911_threaded": {name = "1911 threaded barrel, 5.5 in", type = "barrel_1911", weight = 0.17, barrel_in = 5.5, size = Vector2i(2, 1),
		scene = "res://assets/weapons/parts/barrel_1911_threaded.glb", value = 220,
		description = "Stainless, 0.578-28 thread. Takes a suppressor.",
		slots = {muzzle = {accepts = ["muzzle_45"], at = Vector3(0.0, 0.0, -0.144), parent = "Slide"}}},
	# --- muzzle devices
	"supp_45": {name = ".45 suppressor", type = "muzzle_45", field = true, weight = 0.28, size = Vector2i(2, 1), size_add = Vector2i(1, 0),
		loudness = 0.3, recoil = -0.12, ergo = -10, length = 0.188, flash = false, sound = "shot_45_supp", on_mount = true,
		scene = "res://assets/weapons/parts/supp_45.glb", value = 700,
		description = "Subsonic .45 is quiet through a can: about 30% as loud, no flash. Heavy on the front."},
	# --- grips. Each 1911 is built with its own (model_node: that node of the gun's model); on
	#     another 1911 the part's own model goes on instead.
	"grips_1911_walnut": {name = "1911 rosewood grips", type = "grips_1911", weight = 0.05, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/grips_1911_walnut.glb", model_node = "GripsRosewood", value = 30,
		description = "Double-diamond checkered rosewood, the Government Model's stock grips."},
	"grips_1911_ww1": {name = "1911 walnut grips (WWI)", type = "grips_1911", weight = 0.05, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/grips_1911_ww1.glb", model_node = "GripsWalnut", value = 60,
		description = "Coarse double-diamond checkered walnut, as issued in 1918."},
	"grips_1911_g10": {name = "1911 G10 grips", type = "grips_1911", weight = 0.04, ergo = 2, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/grips_1911_g10.glb", model_node = "GripsG10", value = 50,
		description = "Thin black G10 with an aggressive texture: they don't slip in a wet hand."},
	"grips_1911_rubber": {name = "1911 wraparound rubber grips", type = "grips_1911", weight = 0.06, ergo = 6, recoil = -0.06, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/grips_1911_rubber.glb", value = 40,
		description = "Finger grooves, soaks up some kick."},
	# --- sights (every set's tops 20.4 mm over the bore: the same eye on any 1911)
	"sights_1911_gi": {name = "1911 GI sights", type = "sights_1911", weight = 0.01, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/sights_1911_gi.glb", model_node = "SightsGI", value = 15,
		description = "Small fixed blade and notch."},
	"sights_1911_novak": {name = "1911 Novak-style sights", type = "sights_1911", weight = 0.012, ergo = 3, ads = 1.1, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/sights_1911_novak.glb", model_node = "SightsNovak", value = 70,
		description = "A low, snag-free rear with a wide notch, and three white dots. Quicker to find."},
	"sights_1911_night": {name = "1911 tritium night sights", type = "sights_1911", weight = 0.012, ergo = 4, ads = 1.15, glow = true, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/sights_1911_night.glb", value = 120,
		description = "Three glowing dots. Faster to line up, readable in the dark."},
	# --- mounts and tactical devices
	"rail_1911": {name = "1911 dust-cover rail adapter", type = "mount_1911", weight = 0.09, ergo = -2, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/rail_1911.glb", value = 45,
		description = "Clamps under the frame. Adds a rail for a light.",
		slots = {tactical = {accepts = ["tactical_rail"], at = Vector3(0.0, -0.0328, -0.061)}}},
	# --- M4 furniture. The stock parts are pieces of the M4's own model (model_node);
	#     the others are their own models, built in gun space (handguards) or from
	#     the thread shoulder (muzzle devices).
	"rail_m4_quad": {name = "M4 quad rail (RIS)", type = "handguard_m4", weight = 0.29, scene = "", size = Vector2i(3, 1),
		model_node = "Handguard", value = 250,
		description = "Four Picatinny rails round the barrel. Takes a light underneath. Heavy, and sharp on the hand.",
		slots = {tactical = {accepts = ["tactical_rail"], at = Vector3(0.0, -0.0304, -0.17)}}},
	"handguard_m4_std": {name = "M4 ribbed handguard", type = "handguard_m4", weight = 0.20, ergo = 3, size = Vector2i(3, 1),
		scene = "res://assets/weapons/parts/handguard_m4_std.glb", value = 60,
		description = "The issue oval handguards: ribbed polymer over a double heat shield. Light and comfortable, but nowhere to mount a light."},
	"handguard_m4_mlok": {name = "Polymer M-LOK handguard", type = "handguard_m4", weight = 0.15, ergo = 5, size = Vector2i(3, 1),
		scene = "res://assets/weapons/parts/handguard_m4_mlok.glb", value = 45,
		description = "Drop-in carbine-length polymer handguard with M-LOK slots, a short rail section underneath for a light, and a front lip to stop your hand.",
		slots = {tactical = {accepts = ["tactical_rail"], at = Vector3(0.0, -0.0304, -0.165)}}},
	"stock_m4_6pos": {name = "M4 six-position stock", type = "stock_m4", weight = 0.23, scene = "", size = Vector2i(2, 1),
		model_node = "buttstock", value = 50,
		description = "Collapsible carbine stock, set at the fourth notch."},
	"carry_m4": {name = "M4 carry handle (rear sight)", type = "rsight_m4", weight = 0.25, scene = "", size = Vector2i(2, 1),
		model_node = "RearSight", blocks = ["rear_sight"], value = 90,
		description = "Detachable carry handle on the flat-top rail, with the flip rear aperture lined up with the A2 front sight post. Take it off to mount an optic."},
	"fh_a2": {name = "A2 birdcage flash hider", type = "muzzle_556", weight = 0.06, scene = "", size = Vector2i(1, 1),
		model_node = "flash_hider", value = 15,
		description = "Slotted birdcage, closed at the bottom so it doesn't kick up dust prone. Cuts the flash, not the noise."},
	"fh_fal": {name = "FAL flash hider", type = "muzzle_fal", weight = 0.07, flash_scale = 0.5, length = 0.072, on_mount = true,
		size = Vector2i(1, 1), scene = "res://assets/weapons/parts/fh_fal.glb", value = 50,
		description = "The FAL's long slotted flash hider. Without it the muzzle flash is bigger and the rifle two inches shorter."},
	"fh_scar": {name = "SCAR flash hider", type = "muzzle_556", weight = 0.07, flash_scale = 0.6, length = 0.042, on_mount = true,
		size = Vector2i(1, 1), scene = "res://assets/weapons/parts/fh_scar.glb", value = 60,
		description = "The SCAR's own: a closed tube with six long slots. Less flash than a birdcage, and it fits any 1/2-28 barrel."},
	"fh_3prong": {name = "Three-prong flash hider", type = "muzzle_556", weight = 0.07, flash_scale = 0.35, length = 0.056, on_mount = true,
		size = Vector2i(1, 1), scene = "res://assets/weapons/parts/fh_3prong.glb", value = 90,
		description = "Open prongs break the muzzle flash up: much less flash than a birdcage, for night work. Rings a bit when it hits something."},
	"brake_556": {name = "5.56 muzzle brake", type = "muzzle_556", weight = 0.09, recoil = -0.22, loudness = 1.25, flash_scale = 1.4, length = 0.058,
		on_mount = true, size = Vector2i(1, 1), scene = "res://assets/weapons/parts/brake_556.glb", value = 110,
		description = "Side ports throw the gas sideways: about a fifth less kick and the muzzle stays down, but it's louder and the flash is bigger."},
	"supp_556": {name = "5.56 suppressor", type = "muzzle_556", field = true, weight = 0.45, size = Vector2i(2, 1), size_add = Vector2i(1, 0),
		loudness = 0.4, recoil = -0.15, ergo = -8, length = 0.160, flash = false, sound = "shot_556_supp", on_mount = true,
		scene = "res://assets/weapons/parts/supp_556.glb", value = 900,
		description = "Direct-thread can, 6.3 in long. Takes the muzzle blast down to about 40% and hides the flash; the bullet still cracks past - 5.56 is supersonic. Heavy on the front."},
	# --- optics (on a Picatinny rail) and backup iron sights
	"rds_micro": {name = "Micro red dot (2 MOA)", type = "optic", weight = 0.11, ergo = -1, size = Vector2i(1, 1), on_mount = true,
		axis_h = 0.040, magnification = 1.0, reticle = {kind = "dot", moa = 2.0, color = Color(1.0, 0.12, 0.08)},
		scene = "res://assets/weapons/parts/rds_micro.glb", value = 450,
		description = "A small tube red dot on a lower-1/3 riser: a 2 MOA dot that stays on target wherever your eye is behind it. The irons show in the bottom of the window."},
	"rds_pistol": {name = "Pistol red dot (3.25 MOA)", type = "optic", weight = 0.034, ergo = 0, size = Vector2i(1, 1), on_mount = true,
		needs_ids = true, axis_h = 0.014, magnification = 1.0, reticle = {kind = "dot", moa = 3.25, color = Color(1.0, 0.12, 0.08)},
		scene = "res://assets/weapons/parts/rds_pistol.glb", value = 500,
		description = "A small open-emitter red dot for a pistol slide (on an adapter plate). The dot rides the slide; the stock irons sit below its window."},
	"holo": {name = "Holographic sight (68 MOA ring, 1 MOA dot)", type = "optic", weight = 0.32, ergo = -3, size = Vector2i(2, 1), on_mount = true,
		axis_h = 0.0442, magnification = 1.0, reticle = {kind = "holo", moa = 1.0, ring = 34.0, color = Color(1.0, 0.15, 0.1)},
		scene = "res://assets/weapons/parts/holo.glb", value = 600,
		description = "EXPS3-style holographic sight: a 1.2 x 0.8 in window under a hood, a 68 MOA ring round a 1 MOA dot. Fast up close, still precise at range. Sits 1.74 in over the rail, so the irons show in the bottom third."},
	"prism_4x": {name = "4x32 prism scope", type = "optic", weight = 0.45, ergo = -6, ads = 0.85, size = Vector2i(2, 1), on_mount = true,
		axis_h = 0.040, magnification = 4.0, fov = 7.0, eye_relief = 0.038, ocular_z = 0.082,
		reticle = {kind = "chevron", moa = 2.0, color = Color(1.0, 0.2, 0.1)},
		scene = "res://assets/weapons/parts/prism_4x.glb", value = 1200,
		description = "4x magnification, 7 degree field, an illuminated chevron with bullet-drop marks for 300-600 m. Eye relief is short: 1.5 in. Slower to get on target."},
	# Variable rifle scope: magnification set with the D-pad while aiming (zoom = min,
	# max power); its field of view is fov_x1 / power. First focal plane: the mil-dots
	# measure true at every power.
	"scope_mildot": {name = "3.5-10x40 tactical scope (mil-dot)", type = "optic", weight = 0.62, ergo = -8, ads = 0.75, size = Vector2i(3, 1),
		on_mount = true, axis_h = 0.024, magnification = 10.0, zoom = Vector2(3.5, 10.0), fov_x1 = 20.0, eye_relief = 0.092, ocular_z = 0.1345,
		reticle = {kind = "mildot", moa = 0.86, color = Color(0.02, 0.02, 0.02)},
		scene = "res://assets/weapons/parts/scope_mildot.glb", value = 1500,
		description = "3.5-10x variable, 30 mm tube, in rings. While aiming, D-pad left / right turn the power down / up. Mil-dot reticle in the first focal plane: dots 1 mil apart (3.6 in at 100 yd) at every power, for holdover and ranging. 3.6 in of eye relief."},
	# The Steyr AUG A1's own scope (part of its receiver: model_node). Swarovski 1.5x,
	# 14 mm objective, 70 mm eye relief; the field (13.5 deg) is what its 25 mm eyepiece shows
	# from 70 mm at 1.5x (Steyr lists 150 mils for the later A3 scope); a black ring 6 mils across inside,
	# 12 outside, so a man 1.8 m tall fills the inside at 300 m.
	"scope_aug": {name = "AUG A1 1.5x scope", type = "scope_aug", optic = true, weight = 0.0, size = Vector2i(2, 1),
		model_node = "Scope", axis_h = 0.0, magnification = 1.5, fov = 13.5, eye_relief = 0.070, ocular_z = 0.0, view_radius = 0.82,
		reticle = {kind = "ring", moa = 10.31, ring = 20.63, color = Color(0.02, 0.02, 0.02)}, value = 600,
		# view_radius: up close the eyepiece fills most of your eye, so the scope picture is a big circle (fraction of
		# half the screen height) rather than its 13.5 deg true field, which would be a pinhole at 1.5x.
		description = "The AUG A1's built-in 1.5x scope: a black ring, the target goes in the middle. Comes off only at a bench, and only for another AUG A1 scope."},
	"buis_rear": {name = "Flip-up rear sight (BUIS)", type = "buis_rear", weight = 0.06, size = Vector2i(1, 1), on_mount = true,
		scene = "res://assets/weapons/parts/buis_rear.glb", value = 80,
		description = "Folding rear aperture for the back of a flat-top rail. Lines up with the front sight post; looks through a red dot underneath the dot."},
	# --- Mossberg 500. The standard barrel, stock and forend are pieces of the gun's own
	#     model; the rest are built in gun space by m500_parts_build.py.
	"barrel_m500_18": {name = "Mossberg 500 barrel, 18.5 in", type = "barrel_m500", weight = 0.75, barrel_in = 18.5, scene = "",
		model_node = "Barrel", size = Vector2i(5, 1), value = 120,
		description = "Plain 18.5 in cylinder-bore barrel with a brass bead.",
		slots = {heat_shield = {accepts = ["heat_shield_m500"]}}},
	"barrel_m500_20": {name = "Mossberg 500 barrel, 20 in", type = "barrel_m500", weight = 0.81, barrel_in = 20.0, ergo = -2,
		muzzle_z = -0.509, scene = "res://assets/weapons/parts/barrel_m500_20.glb", size = Vector2i(5, 1), value = 160,
		description = "1.5 in longer: a little more velocity from every load and a touch more muzzle weight. Bead sight.",
		slots = {heat_shield = {accepts = ["heat_shield_m500"]}}},
	"heat_shield_m500": {name = "Barrel heat shield", type = "heat_shield_m500", weight = 0.09, ergo = 1, size = Vector2i(3, 1),
		scene = "res://assets/weapons/parts/heat_shield_m500.glb", value = 35,
		description = "Perforated steel over the barrel: you can grab it after a long string of buckshot."},
	"stock_m500_std": {name = "Mossberg 500 standard stock", type = "stock_m500", weight = 0.45, scene = "",
		model_node = ["Stock", "Pad"], size = Vector2i(3, 2), value = 60,
		description = "Synthetic field stock with a thick recoil pad."},
	"stock_m500_pg": {name = "Pistol-grip stock", type = "stock_m500", weight = 0.52, ergo = 3, recoil = -0.06, size = Vector2i(3, 2),
		arms = "res://assets/viewmodels/arms/arms_shotgun_pg.glb",     # the right hand on the pistol grip
		scene = "res://assets/weapons/parts/stock_m500_pg.glb", value = 110,
		description = "A real pistol grip and a straight comb: the gun comes straight back into your shoulder instead of rolling up. Easier to hold on target."},
	"forend_m500_std": {name = "Mossberg 500 ribbed forend", type = "forend_m500", weight = 0.15, scene = "",
		model_node = "Forend", model_mesh_only = true, size = Vector2i(2, 1), value = 30,
		description = "The ribbed synthetic slide handle."},
	"forend_m500_light": {name = "Weapon-light forend", type = "forend_m500", weight = 0.36, ergo = -2, size = Vector2i(2, 1),
		light = {range = 30.0, energy = 7.5, angle = 22.0}, beam_at = Vector3(-0.017, -0.036, -0.346),
		scene = "res://assets/weapons/parts/forend_m500_light.glb", value = 260,
		description = "Slide handle with a light built into the front. D-pad down turns it on; it rides back and forth with the pump."},
	"saddle_m500": {name = "Side saddle (6 shells)", type = "saddle_m500", weight = 0.1, capacity = 6, size = Vector2i(2, 1),
		scene = "res://assets/weapons/parts/saddle_m500.glb", value = 70,
		description = "Shell carrier on the left of the receiver. With the tube full, X fills it from your pockets; reloading takes from it first, and faster."},
	# --- MP5. The slim handguard and fixed stock are pieces of the gun's own model; the
	#     rest are built in gun space by mp5_parts_build.py (the can from its back face).
	"handguard_mp5_slim": {name = "MP5 slim handguard", type = "handguard_mp5", weight = 0.09, scene = "",
		model_node = "Handguard", size = Vector2i(2, 1), value = 40,
		description = "The slim polymer handguard. Light and narrow; nowhere to put a light."},
	"handguard_mp5_light": {name = "MP5 weapon-light handguard", type = "handguard_mp5", weight = 0.30, ergo = -2, size = Vector2i(2, 1),
		light = {range = 30.0, energy = 7.5, angle = 22.0}, beam_at = Vector3(0.0, -0.023, -0.1865),
		scene = "res://assets/weapons/parts/handguard_mp5_light.glb", value = 300,
		description = "Wide handguard with a light built into its nose and pressure pads under your fingers. D-pad down turns it on. Fatter in the hand."},
	"stock_mp5_a2": {name = "MP5 fixed stock (A2)", type = "stock_mp5", weight = 0.32, scene = "",
		model_node = "Stock", size = Vector2i(2, 2), value = 80,
		description = "The solid polymer stock: a firm cheek weld and steady in the shoulder."},
	"stock_mp5_a3": {name = "MP5 retractable stock (A3)", type = "stock_mp5", weight = 0.66, ergo = 2, recoil = 0.06, size = Vector2i(2, 1),
		size_add = Vector2i(-1, 0), scene = "res://assets/weapons/parts/stock_mp5_a3.glb", value = 220,
		description = "Two steel struts and a curved butt plate. Collapsed in your gear (the gun takes a square less), pulled out when you shoulder it. Heavier, and a thin cheek weld kicks a little more."},
	"claw_mp5": {name = "MP5 claw mount (rail)", type = "mount_mp5", field = true, weight = 0.18, ergo = -1, size = Vector2i(2, 1),
		scene = "res://assets/weapons/parts/claw_mp5.glb", value = 180,
		description = "Clamps onto the receiver's welded notches with a lever, no tools. A Picatinny rail for an optic up top; the irons still show through underneath. Optics sit high on it.",
		slots = {optic = {accepts = ["optic"], at = Vector3(0.0, 0.062, 0.070)}}},
	"supp_mp5": {name = "MP5 3-lug suppressor", type = "muzzle_mp5", field = true, weight = 0.36, size = Vector2i(2, 1), size_add = Vector2i(1, 0),
		loudness = 0.35, loudness_sub = 0.21, recoil = -0.1, ergo = -6, length = 0.200, flash = false, sound = "shot_9mm_supp", on_mount = true,
		scene = "res://assets/weapons/parts/supp_mp5.glb", value = 850,
		description = "Quick-detach can for the 3-lug barrel, 7.9 in long. About a third as loud, no flash. With 147gr subsonic there's no crack either: quieter still."},
	# --- MAC-10. The stock is a piece of the gun's own model (folded, or pulled out: its
	#     `fold` values replace its own while the item has meta "extended"); the rest are
	#     built in gun space by mac10_parts_build.py (the can from its back face).
	"stock_mac10": {name = "MAC-10 wire stock", type = "stock_mac10", weight = 0.30, scene = "", model_node = "StockFolded",
		size = Vector2i(2, 1), value = 120,
		description = "Telescoping wire stock. Folded over the receiver it stays out of the way; pulled out (Y on it in the gun's parts) it goes to your shoulder: much less kick and climb, but the gun is a square longer.",
		fold = {model_node = "StockOut", recoil = -0.35, ergo = -4, size_add = Vector2i(1, 0), view = {
			# Shouldered: the eye 3.5 in behind the peep.
			hip = Vector3(0.12, -0.135, -0.29), hip_rot = Vector3(1.5, 2.5, -5.0), aim = Vector3(0.0, -0.035, -0.192),
			sprint = Vector3(0.06, -0.16, -0.27), sprint_rot = Vector3(-24.0, 40.0, 14.0), kick_pos = Vector3(0.0, 0.004, 0.03), kick_rot = 4.5}}},
	"supp_mac10": {name = "MAC-10 suppressor", type = "muzzle_mac10", field = true, weight = 0.545, size = Vector2i(2, 1), size_add = Vector2i(2, 0),
		loudness = 0.25, recoil = -0.15, ergo = -8, length = 0.291, flash = false, sound = "shot_45_supp", on_mount = true,
		scene = "res://assets/weapons/parts/supp_mac10.glb", value = 900,
		description = "The long Sionics-style can, 11.5 in, screws onto the barrel's thread. .45 is subsonic already: about a quarter as loud, no flash. Something to hold on to, too."},
	"strap_mac10": {name = "MAC-10 strap", type = "strap_mac10", field = true, weight = 0.04, ergo = 4, recoil = -0.12, size = Vector2i(1, 1),
		arms = "res://assets/viewmodels/arms/arms_mac10_strap.glb", scene = "res://assets/weapons/parts/strap_mac10.glb", value = 25,
		description = "A nylon loop from the hook under the barrel to the trigger guard. Your other hand pulls against it: it holds the muzzle down in auto."},
	"rail_mac10": {name = "MAC-10 rail mount", type = "mount_mac10", field = true, weight = 0.14, ergo = -1, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/rail_mac10.glb", value = 150,
		description = "Clamps to the sides of the receiver with thumb screws and bridges over the cocking knob. A Picatinny rail for an optic; the irons still show through underneath.",
		slots = {optic = {accepts = ["optic"], at = Vector3(0.0, 0.050, -0.012)}}},
	# --- Glock 30. The stock barrel and the optic cut's cover plate are pieces of its own
	#     model; the rest ride the slide, built in gun space by glock30_parts_build.py.
	"barrel_g30": {name = "Glock 30 barrel, 3.78 in", type = "barrel_g30", weight = 0.11, barrel_in = 3.78, scene = "", model_node = "Barrel",
		size = Vector2i(1, 1), description = "The stock barrel. Not threaded."},
	"barrel_g30_threaded": {name = "Glock 30 threaded barrel, 4.35 in", type = "barrel_g30", weight = 0.125, barrel_in = 4.35, size = Vector2i(2, 1),
		muzzle_z = -0.1106, scene = "res://assets/weapons/parts/barrel_g30_threaded.glb", value = 200,
		description = "Sticks out 0.6 in past the slide, cut .578-28: takes the .45 suppressor. A little more speed too.",
		slots = {muzzle = {accepts = ["muzzle_45"], at = Vector3(0.0, 0.0, -0.1106), parent = "Slide"}}},
	"cover_g30": {name = "Glock optic cut cover plate", type = "plate_g30", weight = 0.008, scene = "", model_node = "MosCover",
		size = Vector2i(1, 1), description = "Fills the optic cut in the slide."},
	"plate_g30_rmr": {name = "Glock optic adapter plate", type = "plate_g30", weight = 0.02, size = Vector2i(1, 1),
		scene = "res://assets/weapons/parts/plate_g30_rmr.glb", value = 60,
		description = "Screws into the slide's optic cut in place of the cover plate (workbench) and takes a pistol red dot.",
		slots = {optic = {accepts = ["optic"], ids = ["rds_pistol"], at = Vector3(0.0, 0.0124, 0.0375), parent = "Slide"}}},
	# --- AKM. The slant brake is a piece of its own model; the can and the side mount are
	#     built in gun space by akm_parts_build.py (the can from its back face).
	"brake_ak": {name = "AKM slant brake", type = "muzzle_akm", weight = 0.03, recoil = -0.08, scene = "", model_node = "Brake",
		size = Vector2i(1, 1), value = 20,
		description = "The AKM's slant-cut compensator: the gas pushes the muzzle down and left against the climb in auto."},
	"supp_762": {name = "7.62x39 suppressor", type = "muzzle_akm", field = true, weight = 0.55, size = Vector2i(2, 1), size_add = Vector2i(1, 0),
		loudness = 0.4, loudness_sub = 0.22, recoil = -0.15, ergo = -8, length = 0.19, flash = false, sound = "shot_762_supp", on_mount = true,
		scene = "res://assets/weapons/parts/supp_762.glb", value = 950,
		description = "A 7.5 in can on the AK's left-hand thread in place of the brake. Ball ammo still cracks past (it's supersonic): about 40% as loud. With US subsonic it's just a thump and the action."},
	"mount_ak": {name = "AK side-rail optic mount", type = "mount_ak", field = true, weight = 0.25, ergo = -2, size = Vector2i(2, 1),
		scene = "res://assets/weapons/parts/mount_ak.glb", value = 160,
		description = "Clamps on the dovetail down the left of the receiver and holds a Picatinny rail over the top cover. Takes the red dot, holo or 4x. Comes off in seconds; the irons are under it.",
		slots = {optic = {accepts = ["optic"], at = Vector3(0.0, 0.044, 0.08)}}},
	# --- UMP45. The stock is a piece of its own model (folded along the right side, or out:
	#     `fold` applies while the item has meta "extended"); the can and the foregrip are
	#     built by ump45_parts_build.py around their mount points.
	"stock_ump": {name = "UMP side-folding stock", type = "stock_ump", weight = 0.22, scene = "", model_node = "StockFolded",
		size = Vector2i(2, 1), value = 150,
		description = "Polymer skeleton stock on a hinge at the back of the receiver. Folded along the right side the gun is short; out (Y on it in the gun's parts) it's on your shoulder: much less kick and climb, but a square longer.",
		fold = {model_node = "StockOut", recoil = -0.3, ergo = -2, size_add = Vector2i(1, 0), view = {
			# Shouldered: the eye 3.5 in behind the aperture.
			hip = Vector3(0.12, -0.135, -0.29), hip_rot = Vector3(1.5, 2.5, -5.0), aim = Vector3(0.0, -0.0621, -0.267),
			sprint = Vector3(0.06, -0.16, -0.29), sprint_rot = Vector3(-24.0, 40.0, 14.0), kick_pos = Vector3(0.0, 0.004, 0.03), kick_rot = 4.0}}},
	# --- MP40: the underfolding stock is a piece of its own model (StockFolded / StockOut).
	"stock_mp40": {name = "MP40 folding stock", type = "stock_mp40", weight = 0.4, scene = "", model_node = "StockFolded",
		size = Vector2i(2, 1), value = 160,
		description = "Two steel arms on a hinge at the back of the frame and a curved butt plate. Folded under, the gun is 25 in; out (Y on it in the gun's parts) it's 33 in and on your shoulder: much less kick and climb, but a square longer.",
		fold = {model_node = "StockOut", recoil = -0.3, ergo = -2, size_add = Vector2i(1, 0), view = {
			# Shouldered: the eye on the stock arms, 9.5 in behind the rear notch, 2 in behind the hinge plate.
			hip = Vector3(0.12, -0.135, -0.29), hip_rot = Vector3(1.5, 2.5, -5.0), aim = Vector3(0.0, -0.0291, -0.4292),
			sprint = Vector3(0.06, -0.16, -0.29), sprint_rot = Vector3(-24.0, 40.0, 14.0), kick_pos = Vector3(0.0, 0.003, 0.025), kick_rot = 3.0}}},
	# --- Uzi, MP7, Vector, SPAS-12: their stocks are pieces of their own models (StockFolded / StockOut).
	"stock_uzi": {name = "Uzi folding stock", type = "stock_uzi", weight = 0.3, scene = "", model_node = "StockFolded",
		size = Vector2i(2, 1), value = 140,
		description = "Two steel struts hinged in the middle, folded up under the back of the receiver. Out (Y on it in the gun's parts) the Uzi is 25.6 in long and on your shoulder: much less kick and climb, but a square longer.",
		fold = {model_node = "StockOut", recoil = -0.3, ergo = -2, size_add = Vector2i(1, 0), view = {
			hip = Vector3(0.12, -0.135, -0.29), hip_rot = Vector3(1.5, 2.5, -5.0), aim = Vector3(0.0, -0.0622, -0.2641),
			sprint = Vector3(0.06, -0.16, -0.29), sprint_rot = Vector3(-24.0, 40.0, 14.0), kick_pos = Vector3(0.0, 0.004, 0.03), kick_rot = 4.0}}},
	"stock_mp7": {name = "MP7 sliding stock", type = "stock_mp7", weight = 0.2, scene = "", model_node = "StockFolded",
		size = Vector2i(2, 1), value = 180,
		description = "Two steel rods and a plastic butt that slide into the receiver. In, the MP7 is 16.3 in long; out (Y on it in the gun's parts) it's 25 in and on your shoulder: steadier, less climb, a square longer.",
		fold = {model_node = "StockOut", recoil = -0.25, ergo = -2, size_add = Vector2i(1, 0), view = {
			hip = Vector3(0.12, -0.135, -0.3), hip_rot = Vector3(1.5, 2.5, -5.0), aim = Vector3(0.0, -0.0734, -0.2391),
			sprint = Vector3(0.06, -0.16, -0.29), sprint_rot = Vector3(-24.0, 40.0, 14.0), kick_pos = Vector3(0.0, 0.004, 0.03), kick_rot = 4.0}}},
	"stock_vector": {name = "Vector folding stock", type = "stock_vector", weight = 0.3, scene = "", model_node = "StockFolded",
		size = Vector2i(2, 1), value = 170,
		description = "A polymer skeleton stock on a hinge at the back. Folded along the right side the Vector is 16 in long; out (Y on it in the gun's parts) it's 24 in and on your shoulder: steadier still, a square longer.",
		fold = {model_node = "StockOut", recoil = -0.25, ergo = -2, size_add = Vector2i(1, 0), view = {
			hip = Vector3(0.12, -0.15, -0.26), hip_rot = Vector3(1.5, 2.5, -5.0), aim = Vector3(0.0, -0.0786, -0.299),
			sprint = Vector3(0.06, -0.16, -0.29), sprint_rot = Vector3(-24.0, 40.0, 14.0), kick_pos = Vector3(0.0, 0.004, 0.03), kick_rot = 4.0}}},
	# --- FN P90: its ring sight (part of the body: model_node). No magnification; a circle with a dot in it.
	"sight_p90": {name = "P90 ring sight", type = "sight_p90", optic = true, weight = 0.0, size = Vector2i(2, 1),
		model_node = "Optic", axis_h = 0.0, magnification = 1.0, reticle = {kind = "holo", moa = 2.5, ring = 60.0, color = Color(1.0, 0.75, 0.25)}, value = 400,
		description = "The P90's built-in reflex sight: an amber circle with a dot in the middle, both eyes open. Comes off only at a bench, and only for another one."},
	"stock_spas": {name = "SPAS-12 folding stock", type = "stock_spas", weight = 0.4, scene = "", model_node = "StockFolded",
		size = Vector2i(2, 1), value = 220,
		description = "Two steel arms and a butt plate with a hook that goes under your forearm. Folded over the top the SPAS-12 is 32 in long; out (Y on it in the gun's parts) it's about 43 in and on your shoulder: much less kick, but a square longer.",
		fold = {model_node = "StockOut", recoil = -0.3, ergo = -2, size_add = Vector2i(1, 0), view = {
			hip = Vector3(0.1, -0.06, -0.32), hip_rot = Vector3(1.5, 2.5, -5.0), aim = Vector3(0.0, -0.03, -0.3435),
			sprint = Vector3(0.06, -0.16, -0.29), sprint_rot = Vector3(-24.0, 40.0, 14.0), kick_pos = Vector3(0.0, 0.004, 0.03), kick_rot = 4.0}}},
	# --- FN SCAR-L: the side-folding stock is a piece of its own model (StockFolded / StockOut).
	"stock_scar": {name = "SCAR folding stock", type = "stock_scar", weight = 0.45, scene = "", model_node = "StockFolded",
		size = Vector2i(2, 1), value = 250,
		description = "Polymer stock with a cheek piece, on a hinge at the back of the upper. Folded along the right side the rifle is 26 in; out (Y on it in the gun's parts) it's 36.4 in and on your shoulder: much less kick, but a square longer.",
		fold = {model_node = "StockOut", recoil = -0.35, ergo = -2, size_add = Vector2i(1, 0), view = {
			# Shouldered: the eye on the comb, 6 in behind the peep (the sight picture).
			hip = Vector3(0.12, -0.15, -0.30), hip_rot = Vector3(1.5, 2.5, -5.0), aim = Vector3(0.0, -0.086, -0.3191),
			sprint = Vector3(0.06, -0.16, -0.30), sprint_rot = Vector3(-24.0, 40.0, 14.0), kick_pos = Vector3(0.0, 0.004, 0.035), kick_rot = 5.0}}},
	# --- Saiga-12K: the side-folding stock is a piece of its own model (StockFolded / StockOut).
	"stock_saiga": {name = "Saiga-12K folding stock", type = "stock_saiga", weight = 0.45, scene = "", model_node = "StockFolded",
		size = Vector2i(2, 1), value = 150,
		description = "Polymer stock on a hinge at the back of the receiver. Folded along the right side the gun is 26 in; out (Y on it in the gun's parts) it's 35.7 in and on your shoulder: much less kick, but a square longer.",
		fold = {model_node = "StockOut", recoil = -0.35, ergo = -2, size_add = Vector2i(1, 0), view = {
			# Shouldered: the eye on the comb, 11.4 in behind the notch.
			hip = Vector3(0.10, -0.09, -0.30), hip_rot = Vector3(1.5, 2.5, -5.0), aim = Vector3(0.0, -0.0485, -0.2747),
			sprint = Vector3(0.06, -0.12, -0.30), sprint_rot = Vector3(-24.0, 40.0, 14.0), kick_pos = Vector3(0.0, 0.005, 0.045), kick_rot = 5.0}}},
	"supp_ump45": {name = "UMP45 suppressor", type = "muzzle_ump", field = true, weight = 0.42, size = Vector2i(2, 1), size_add = Vector2i(1, 0),
		loudness = 0.25, recoil = -0.1, ergo = -6, length = 0.19, flash = false, sound = "shot_45_supp", on_mount = true,
		scene = "res://assets/weapons/parts/supp_ump45.glb", value = 850,
		description = "A 7.5 in .45 can that screws onto the UMP's thread. .45 ACP is subsonic already: about a quarter as loud, no flash."},
	"vfg": {name = "Vertical foregrip", type = "foregrip", field = true, weight = 0.11, ergo = 4, recoil = -0.08, size = Vector2i(1, 1),
		on_mount = true, arms = "res://assets/viewmodels/arms/arms_ump45_vfg.glb", scene = "res://assets/weapons/parts/vfg.glb", value = 60,
		description = "A polymer grip that clamps onto a bottom rail. Your other hand holds it like a second pistol grip: steadier in auto."},
	"light_m3": {name = "Weapon light (M3-style)", type = "tactical_rail", weight = 0.12, ergo = -3, size = Vector2i(1, 1), on_mount = true,
		light = {range = 28.0, energy = 7.0, angle = 20.0}, scene = "res://assets/weapons/parts/light_m3.glb", value = 150,
		description = "D-pad down turns it on. Lights up dark rooms - and you."},
}

## Magazines (items in ItemDB with mag_family): family -> calibre, for reference.
const MAG_FAMILIES := {"mag_1911": ".45 ACP", "stanag": "5.56 NATO", "tube_m500": "12 gauge", "tube_m1897": "12 gauge", "tube_benelli": "12 gauge", "mp5_9mm": "9x19mm", "box_r700": ".308 Win", "mac10_45": ".45 ACP", "glock_45": ".45 ACP", "beretta_9": "9x19mm", "cyl_python": ".357 Magnum", "speedloader_357": ".357 Magnum", "ak_762": "7.62x39", "ump_45": ".45 ACP", "thompson_45": ".45 ACP", "mp40_9mm": "9x19mm", "m14_762": ".308 Win", "fal_762": ".308 Win", "glock_9mm": "9x19mm", "garand_clip": ".30-06", "stg44_792": "7.92x33 Kurz", "saiga_12": "12 gauge", "ppsh_762t": "7.62x25 Tokarev", "aug_556": "5.56 NATO", "tube_1894": ".357 Magnum", "box_k98": "7.92x57 Mauser",
	"deagle_50": ".50 AE", "cyl_m29": ".44 Magnum", "speedloader_44": ".44 Magnum", "uzi_9mm": "9x19mm", "tec9_9mm": "9x19mm", "mp7_46": "4.6x30mm",
	"p90_57": "5.7x28mm", "famas_556": "5.56 NATO", "m60_belt": ".308 Win", "tube_spas": "12 gauge", "chambers_sawedoff": "12 gauge"}

## How a gun is handled and animated (a weapon's `rig` overrides these; the 1911's are the defaults).
##   anim: "pistol" (Slide/Hammer), "rifle" (Bolt carrier, ChargingHandle, DustCover, Selector) or
##         "pump" (Forend and Bolt ride back `travel` m per pump; cycle = one pump, reload = one shell,
##         reload_empty = getting the first shell to the loading port; tube magazine, no mag swaps) or
##         "bolt" (a turn-bolt: Bolt turns bolt_lift deg and runs back `travel` m, Shroud runs back;
##         cycle = one full bolt cycle, reload = one round, reload_empty = opening the bolt;
##         knob / grip_hand: where the right hand goes to work it; internal box magazine) or
##         "lever" (a lever action: Lever turns lever_deg about lever_pin, Bolt runs back `travel` m,
##         Hammer cocks; grip_hand: the fingers in the lever loop; cycle/reload as "pump"; tube magazine)
##   travel: m the slide/bolt runs back; cycle: s for one cycle; reload(_empty): s
##   mag_axis / mag_drop: direction (gun space) and distance the magazine comes out
##   zero_m / zero_ammo: where the sights cross the bullet path, for which load
##   casing: (radius, length) m; flash: muzzle flash size m
##   recoil_k: kick per unit of bullet momentum; view_kick: viewmodel jolt; bloom: spread added per shot
##   sight_hold: extra spread aimed (degrees); auto_climb: muzzle climb kept in auto
##   view: first-person poses (gun-model origin relative to the camera) and arms model
##   tp: third-person hold: model offset from the head, and hand markers (gun space)
## Special finishes a gun can have (InvItem meta "finish"). The model's metal parts are
## repainted: materials whose names contain one of `on` (and none of `off`). value: what it
## adds to the gun's worth.
const FINISHES := {
	gold = {name = "Gold-plated", value = 3500, color = Color(1.0, 0.72, 0.22), metallic = 0.35, roughness = 0.28,
		on = ["steel", "stainless", "slide", "finish", "receiver", "chrome", "screwhead", "trigger", "blued", "alu"],
		off = ["inside", "bore", "carrier", "bolt", "stanag", "magazine", "rollmark"]},
}
static var _finished := {}       ## finish + material -> the repainted one

const RIG_DEFAULTS := {
	anim = "pistol", travel = 0.032, cycle = 0.075, reload = 1.7, reload_empty = 2.2, mag_axis = Vector3(0.0, -0.951, 0.309),
	mag_drop = 0.14, zero_m = 22.86, zero_ammo = "45_1_fmj230", casing = Vector2(0.006, 0.023), flash = 0.09,
	recoil_k = 0.72, view_kick = 1.0 / 3.8, bloom = 0.45, sight_hold = 0.12, hip_spread = 1.6, auto_climb = 1.0,
	view = {
		hip = Vector3(0.072, -0.06, -0.215), hip_rot = Vector3(2.0, 4.0, -3.0), aim = Vector3(0.0, -0.0202, -0.40),
		sprint = Vector3(0.05, -0.15, -0.21), sprint_rot = Vector3(-38.0, 22.0, 12.0),
		reload_pos = Vector3(-0.02, 0.025, 0.03), reload_rot = Vector3(18.0, -10.0, 32.0), kick_pos = Vector3(0.0, 0.01, 0.05), kick_rot = 14.0,
		arms = "res://assets/viewmodels/arms/arms.glb",
	},
	tp = {grip = Vector3(0.0, -0.064, 0.057), left = Vector3(-0.035, -0.1, 0.105)},
}


## A weapon's rig with the defaults filled in.
static func rig(weapon_id: String) -> Dictionary:
	var r := RIG_DEFAULTS.duplicate(true)
	var own: Dictionary = weapon(weapon_id).get("rig", {})
	for k: String in own:
		if own[k] is Dictionary and r.get(k) is Dictionary:
			(r[k] as Dictionary).merge(own[k], true)
		else:
			r[k] = own[k]
	return r


static func weapon(id: String) -> Dictionary:
	return WEAPONS.get(id, {})


static func part(id: String) -> Dictionary:
	return PARTS.get(id, {})


## A mounted part as it is now: a folding stock that's pulled out (item meta
## "extended") takes its `fold` values over its own.
static func part_of(it: InvItem) -> Dictionary:
	var p := part(it.def.part_id)
	if p.has("fold") and is_extended(it):
		var q := p.duplicate()
		q.merge(p.fold, true)
		return q
	return p


static func is_extended(it: InvItem) -> bool:
	return it != null and bool(it.get_meta("extended", false))


## The folding stock on this gun (or null).
static func folding_stock(gun: InvItem) -> InvItem:
	if gun == null:
		return null
	for e: Dictionary in walk(gun):
		if part((e.item as InvItem).def.part_id).has("fold"):
			return e.item
	return null


## Fold or pull out a folding stock. Returns the new state.
static func toggle_fold(stock: InvItem) -> bool:
	stock.set_meta("extended", not is_extended(stock))
	return is_extended(stock)


## The gun's first-person poses: the rig's, with any part's (a stock pulled out) on top.
static func view_pose(gun: InvItem) -> Dictionary:
	var v: Dictionary = (rig(gun.def.weapon_id).view as Dictionary).duplicate()
	for e: Dictionary in walk(gun):
		var p := part_of(e.item)
		if p.has("view"):
			v.merge(p.view, true)
	return v


## The slot table of whatever an item is (a weapon or a part).
static func slots_of(item: InvItem) -> Dictionary:
	if item == null:
		return {}
	if item.def.weapon_id != "":
		return weapon(item.def.weapon_id).get("slots", {})
	if item.def.part_id != "":
		return part(item.def.part_id).get("slots", {})
	return {}


## Can `part_item` go into slot `slot_name` of `owner`?
static func accepts(owner: InvItem, slot_name: String, part_item: InvItem) -> bool:
	var s: Dictionary = slots_of(owner).get(slot_name, {})
	if s.is_empty() or part_item == null:
		return false
	if s.get("magazine", false):
		return part_item.def.is_mag() and part_item.def.mag_family in s.accepts
	if part_item.def.part_id == "" or not part(part_item.def.part_id).type in s.accepts:
		return false
	# Some slots take only some parts of a type (the Glock's plate: a pistol dot), and some
	# parts only go where they're named (a pistol dot needs a plate cut for it).
	var named: bool = s.has("ids") and part_item.def.part_id in s.ids
	if (s.has("ids") or part(part_item.def.part_id).get("needs_ids", false)) and not named:
		return false
	# Something already mounted covers this spot (or the new part would cover a filled one).
	for sn: String in owner.mods:
		if sn != slot_name and slot_name in part(owner.mods[sn].def.part_id).get("blocks", []):
			return false
	for b: String in part(part_item.def.part_id).get("blocks", []):
		if owner.mods.has(b):
			return false
	return true


## Fill a weapon's (or part's) slots with their default parts, recursively.
static func fill_defaults(item: InvItem) -> void:
	for slot_name: String in slots_of(item):
		var s: Dictionary = slots_of(item)[slot_name]
		if s.has("default") and not item.mods.has(slot_name):
			var p := InvItem.create(s.default)
			item.mods[slot_name] = p


## Every part in the tree (depth first), with the slot and owner it sits in.
static func walk(item: InvItem, out: Array = [], owner: InvItem = null, slot_name := "") -> Array:
	if owner != null:
		out.append({item = item, owner = owner, slot = slot_name})
	for sn: String in item.mods:
		walk(item.mods[sn], out, item, sn)
	return out


## Parts you can swap anywhere, by hand, in a few seconds: things on a rail or with a
## quick-detach mount (optics, flip-up sights, the carry handle, lights) and
## suppressors. Everything else - barrels, handguards, stocks, forends, muzzle
## devices that need a wrench, heat shields, side saddles, 1911 internals - needs a
## workbench. Magazines always swap.
const FIELD_TYPES := ["optic", "buis_rear", "rsight_m4", "tactical_rail"]


static func field_swappable(item: InvItem) -> bool:
	if item == null or item.def.is_mag() or item.def.part_id == "":
		return true
	var p := part(item.def.part_id)
	return bool(p.get("field", false)) or String(p.get("type", "")) in FIELD_TYPES


## Every part type that can go anywhere on this gun (its slots, and the slots of
## parts that fit those, and so on).
static func _part_types_for(gun: InvItem) -> Dictionary:
	var types := {}
	for sn: String in weapon(gun.def.weapon_id).get("slots", {}):
		for t: String in weapon(gun.def.weapon_id).slots[sn].get("accepts", []):
			types[t] = true
	var grew := true
	while grew:
		grew = false
		for pid: String in PARTS:
			var p: Dictionary = PARTS[pid]
			if not types.has(String(p.get("type", ""))):
				continue
			for sn: String in p.get("slots", {}):
				for t: String in p.slots[sn].get("accepts", []):
					if not types.has(t):
						types[t] = true
						grew = true
	return types


## Gun parts as loot: [id, weight]. Common bits turn up often, a scope or a
## suppressor rarely.
const LOOT_PARTS := [
	["handguard_m4_std", 10], ["fh_3prong", 9], ["buis_rear", 9], ["heat_shield_m500", 8], ["grips_1911_rubber", 9],
	["grips_1911_walnut", 6], ["light_m3", 8], ["saddle_m500", 8], ["sights_1911_gi", 5], ["rail_1911", 6],
	["rds_micro", 5], ["holo", 4], ["brake_556", 5], ["handguard_m4_mlok", 5], ["stock_m500_pg", 4],
	["barrel_m500_20", 4], ["sights_1911_night", 4], ["forend_m500_light", 3], ["barrel_1911_threaded", 3],
	["grips_1911_ww1", 3], ["grips_1911_g10", 4], ["sights_1911_novak", 4],
	["prism_4x", 2], ["supp_556", 1], ["supp_45", 2], ["scope_mildot", 1],
	["claw_mp5", 5], ["stock_mp5_a3", 4], ["handguard_mp5_light", 3], ["supp_mp5", 2],
	["strap_mac10", 5], ["rail_mac10", 4], ["supp_mac10", 1],
	["barrel_g30_threaded", 3], ["plate_g30_rmr", 3], ["rds_pistol", 2],
	["mount_ak", 4], ["supp_762", 1],
	["vfg", 4], ["supp_ump45", 1],
]


static func loot_part(rng: RandomNumberGenerator) -> InvItem:
	var total := 0
	for l: Array in LOOT_PARTS:
		total += int(l[1])
	var roll := rng.randi() % total
	for l: Array in LOOT_PARTS:
		roll -= int(l[1])
		if roll < 0:
			return InvItem.create(String(l[0]))
	return InvItem.create(String(LOOT_PARTS[0][0]))


## A long gun someone left behind: an MP5, an M4 or a Mossberg, partly loaded, sometimes with
## a few parts already on it.
## The magazine a gun comes with: the one it names (enemy_mag: the Vector's 25-rounder),
## or the first of the family it takes. "" for a gun with a tube, cylinder or chambers.
static func default_mag(id: String) -> String:
	var w := weapon(id)
	if w.has("enemy_mag"):
		return String(w.enemy_mag)
	var fam: Array = w.get("slots", {}).get("magazine", {}).get("accepts", [])
	for d: ItemDef in ItemDB.all():
		if d.is_mag() and d.mag_family in fam and not d.mag_tube:
			return d.id
	return ""


## The movie classics and the modern oddballs, as loot: how often each turns up (the M60 rarely).
const FUN_GUNS := {deagle = 8, m29 = 10, uzi = 12, tec9 = 12, mp7 = 8, vector = 8, p90 = 8, famas = 9, spas12 = 9, sawedoff = 13, m60 = 3}


## One of them as somebody left it: partly loaded, and what goes with it - a spare magazine
## (or a speedloader for the Model 29) and some loose rounds. [gun, the rest...].
## only: pick from these ids.
static func loot_fun_gun(rng: RandomNumberGenerator, only: Array = []) -> Array[InvItem]:
	var ids: Array = FUN_GUNS.keys() if only.is_empty() else only
	var total := 0
	for k: String in ids:
		total += int(FUN_GUNS[k])
	var pick := rng.randi() % total
	var id := ""
	for k: String in ids:
		id = k
		pick -= int(FUN_GUNS[k])
		if pick < 0:
			break
	var w := weapon(id)
	var loads := AmmoDB.all_for(String(w.caliber))
	var ammo: AmmoType = loads[rng.randi() % loads.size()]
	var gun := InvItem.create(id)
	var out: Array[InvItem] = [gun]
	var mag := gun.wpn_mag
	if mag and mag.def.mag_tube:
		for i in rng.randi_range(0, mag.def.mag_capacity):
			mag.tube_push(ammo)
		if id == "m29" and rng.randf() < 0.6:
			out.append(InvItem.speedloader_44(ammo))
		out.append(InvItem.rounds(ammo.id, rng.randi_range(6, 20)))
	else:
		var mag_id := default_mag(id)
		var cap: int = ItemDB.get_def(mag_id).mag_capacity
		gun.wpn_mag = InvItem.magazine(ammo, rng.randi_range(0, cap), mag_id)
		if gun.wpn_mag.mag_count > 0 and rng.randf() < 0.5:
			gun.wpn_chamber = ammo
		if rng.randf() < 0.7:
			out.append(InvItem.magazine(ammo, rng.randi_range(cap / 3, cap), mag_id))
		out.append(InvItem.rounds(ammo.id, rng.randi_range(10, 40)))
	var stock := gun.mods.get("stock") as InvItem
	if stock and part(stock.def.part_id).has("fold") and rng.randf() < 0.5:
		stock.set_meta("extended", true)
	if slots_of(gun).has("optic") and rng.randf() < 0.25:
		gun.mods.optic = InvItem.create(["rds_micro", "holo"][rng.randi() % 2])
	return out


## A MAC-10 as loot: some magazine in it, sometimes a strap or the can on.
static func loot_machine_pistol(rng: RandomNumberGenerator) -> InvItem:
	var loads := AmmoDB.all_for(".45 ACP")
	var gun := InvItem.machine_pistol(loads[rng.randi() % loads.size()], rng.randi_range(0, 30), false)
	if rng.randf() < 0.35:
		gun.mods.strap = InvItem.create("strap_mac10")
	if rng.randf() < 0.15:
		gun.mods.muzzle = InvItem.create("supp_mac10")
	return gun


static func loot_long_gun(rng: RandomNumberGenerator) -> InvItem:
	var gun: InvItem
	var roll := rng.randf()
	if roll >= 0.64 and roll < 0.68:
		# An StG 44 with whatever 7.92 Kurz turns up (as many draws as the AKM below, without its mount).
		var kurz := AmmoDB.all_for("7.92x33 Kurz")
		gun = InvItem.stg44(kurz[rng.randi() % kurz.size()], rng.randi_range(0, 30), rng.randf() < 0.5)
		rng.randf()
		rng.randf()
		return gun
	if roll >= 0.5 and roll < 0.68:
		# An AKM, sometimes with a side mount and an optic on it.
		var sevens := AmmoDB.all_for("7.62x39")
		gun = InvItem.ak(sevens[rng.randi() % sevens.size()], rng.randi_range(0, 30), rng.randf() < 0.5)
		if rng.randf() < 0.25:
			var mnt := InvItem.create("mount_ak")
			mnt.mods.optic = InvItem.create(["rds_micro", "holo", "prism_4x"][rng.randi() % 3])
			gun.mods.mount = mnt
		if rng.randf() < 0.05:
			gun.mods.muzzle = InvItem.create("supp_762")
		return gun
	if roll >= 0.11 and roll < 0.15:
		# An MP40, stock out (as most are found) or folded; the same draws as the MP5 below.
		var nines40 := AmmoDB.all_for("9x19mm")
		gun = InvItem.mp40(nines40[rng.randi() % nines40.size()], rng.randi_range(0, 32), rng.randf() < 0.5)
		if rng.randf() < 0.3:
			(gun.mods.stock as InvItem).set_meta("extended", false)
		for i in 3:
			rng.randf()
		return gun
	if roll >= 0.19 and roll < 0.21:
		# A PPSh-41 (a third of the UMP's share): the drum, or now and then the 35-round box.
		# Seven draws, like the Thompson below.
		var toks := AmmoDB.all_for("7.62x25 Tokarev")
		var load: AmmoType = toks[rng.randi() % toks.size()]
		var left := rng.randi_range(0, 71)
		var cocked := rng.randf() < 0.5
		var box_mag := rng.randf() < 0.3
		gun = InvItem.ppsh(load, mini(left, 35) if box_mag else left, cocked, "mag_ppsh_35" if box_mag else "mag_ppsh_71")
		for i in 3:
			rng.randf()
		return gun
	if roll >= 0.21 and roll < 0.25:
		# A Thompson, drum-less: a 30-round stick, bolt back or not.
		var tfours := AmmoDB.all_for(".45 ACP")
		gun = InvItem.thompson(tfours[rng.randi() % tfours.size()], rng.randi_range(0, 30), rng.randf() < 0.5)
		for i in 4:
			rng.randf()
		return gun
	if roll >= 0.15 and roll < 0.25:
		# A UMP45, stock out, sometimes with an optic, a foregrip, a light or the can.
		var fours := AmmoDB.all_for(".45 ACP")
		gun = InvItem.ump(fours[rng.randi() % fours.size()], rng.randi_range(0, 25), rng.randf() < 0.5)
		if rng.randf() < 0.3:
			gun.mods.optic = InvItem.create(["rds_micro", "holo", "prism_4x"][rng.randi() % 3])
		if rng.randf() < 0.35:
			gun.mods.underrail = InvItem.create("vfg")
		if rng.randf() < 0.2:
			gun.mods.tactical = InvItem.create("light_m3")
		if rng.randf() < 0.06:
			gun.mods.muzzle = InvItem.create("supp_ump45")
		return gun
	if roll < 0.15:
		var nines := AmmoDB.all_for("9x19mm")
		gun = InvItem.smg(nines[rng.randi() % nines.size()], rng.randi_range(0, 30), rng.randf() < 0.5)
		if rng.randf() < 0.3:
			gun.mods.stock = InvItem.create("stock_mp5_a3")
		if rng.randf() < 0.25:
			var claw := InvItem.create("claw_mp5")
			claw.mods.optic = InvItem.create(["rds_micro", "holo", "prism_4x"][rng.randi() % 3])
			gun.mods.mount = claw
		if rng.randf() < 0.2:
			gun.mods.handguard = InvItem.create("handguard_mp5_light")
		if rng.randf() < 0.06:
			gun.mods.muzzle = InvItem.create("supp_mp5")
		return gun
	if roll >= 0.975:
		# An FN FAL (half the M14's share), the same draws as the M14 below.
		var fals := AmmoDB.all_for(".308 Win")
		gun = InvItem.fal(fals[rng.randi() % fals.size()], rng.randi_range(0, 20), rng.randf() < 0.5)
		for i in 3:
			rng.randf()
		return gun
	if roll >= 0.95:
		# An M14, with 7.62 NATO ball or whatever .308 turns up.
		var m14s := AmmoDB.all_for(".308 Win")
		gun = InvItem.m14(m14s[rng.randi() % m14s.size()], rng.randi_range(0, 20), rng.randf() < 0.5)
		for i in 3:
			rng.randf()
		return gun
	if roll >= 0.9:
		# A Remington 700, usually with a scope on (it has no iron sights).
		var threes := AmmoDB.all_for(".308 Win")
		gun = InvItem.bolt_rifle(threes[rng.randi() % threes.size()], rng.randi_range(0, 4), false)
		if rng.randf() < 0.6:
			gun.mods.optic = InvItem.create("scope_mildot")
		return gun
	if roll < 0.5:
		var loads := AmmoDB.all_for("5.56 NATO")
		if roll >= 0.38 and roll < 0.42:
			# A Steyr AUG (its scope is built in); the same draws as the M4 below.
			gun = InvItem.aug(loads[rng.randi() % loads.size()], rng.randi_range(0, 30), rng.randf() < 0.5)
			if rng.randf() < 0.35:
				rng.randi()
			rng.randf()
			return gun
		if roll >= 0.42:
			# An M16A2 (about a third of the 5.56 rifles). It has no rail to dress up, but
			# takes the same draws as the M4 below so the level's rng stays in step.
			gun = InvItem.m16(loads[rng.randi() % loads.size()], rng.randi_range(0, 30), rng.randf() < 0.5)
			if rng.randf() < 0.35:
				rng.randi()
			rng.randf()
			return gun
		if roll >= 0.31 and roll < 0.34:
			# A Kar98k (a third of the M4's share): up to 5 in the box, the chamber empty.
			# The same draws as the M4 below.
			var mausers := AmmoDB.all_for("7.92x57 Mauser")
			gun = InvItem.k98k(mausers[rng.randi() % mausers.size()], rng.randi_range(0, 5), rng.randf() < 0.3)
			rng.randf()
			rng.randf()
			return gun
		if roll >= 0.34:
			# An FN SCAR-L (a share of the M4's), stock out; the same draws as the M4 below.
			gun = InvItem.scar(loads[rng.randi() % loads.size()], rng.randi_range(0, 30), rng.randf() < 0.5)
			if rng.randf() < 0.35:
				gun.mods.upper_rail = InvItem.create(["rds_micro", "holo", "prism_4x"][rng.randi() % 3])
			if rng.randf() < 0.3:
				gun.mods.tactical = InvItem.create("light_m3")
			return gun
		gun = InvItem.rifle(loads[rng.randi() % loads.size()], rng.randi_range(0, 30), rng.randf() < 0.5)
		if rng.randf() < 0.35:
			gun.mods.erase("upper_rail")
			gun.mods.upper_rail = InvItem.create(["rds_micro", "holo", "prism_4x"][rng.randi() % 3])
		if rng.randf() < 0.3:
			gun.mods.handguard.mods.tactical = InvItem.create("light_m3")
	else:
		if roll < 0.72:
			# A Marlin 1894 (.357 or .38 in the tube). The same draws as the Mossberg below.
			var mags := AmmoDB.all_for(".357 Magnum") + AmmoDB.all_for(".38 Special")
			gun = InvItem.marlin(mags[rng.randi() % mags.size()], rng.randi_range(0, 9), rng.randf() < 0.5)
			rng.randf()
			return gun
		if roll >= 0.8 and roll < 0.84:
			# An M1 Garand: a clip in with up to 7 left and one chambered, or shot dry (clip
			# gone, bolt open). The same draws as the Mossberg below.
			var thirties := AmmoDB.all_for(".30-06")
			var load: AmmoType = thirties[rng.randi() % thirties.size()]
			var left := rng.randi_range(0, 7)
			gun = InvItem.garand(load, left, true) if rng.randf() >= 0.2 else InvItem.garand(load, 0, false)
			rng.randf()
			return gun
		var shells := AmmoDB.all_for("12 gauge")
		if roll >= 0.87:
			# A Saiga-12K (a share of the Benelli's): a magazine with up to 8, the stock out or folded.
			gun = InvItem.saiga(shells[rng.randi() % shells.size()], rng.randi_range(0, 8), false, rng.randf() < 0.7)
			rng.randf()
			return gun
		if roll >= 0.84:
			# A Benelli M4 (about a quarter of the shotguns): up to 7 in the tube, now and then a red dot on the rail.
			# It makes the same draws as the Mossberg below so the level's rng stays in step.
			gun = InvItem.benelli(shells[rng.randi() % shells.size()], rng.randi_range(0, 7), false)
			if rng.randf() < 0.3:
				gun.mods.optic = InvItem.create("rds_micro")
			rng.randf()
			return gun
		if roll >= 0.76:
			# A Winchester 1897 (half the Mossberg's share): the riot gun, or now and then the
			# trench gun. The same draws as the Mossberg below.
			var load: AmmoType = shells[rng.randi() % shells.size()]
			var n := rng.randi_range(0, 5)
			gun = InvItem.m1897(load, n, false, rng.randf() < 0.4)
			rng.randf()
			return gun
		gun = InvItem.shotgun(shells[rng.randi() % shells.size()], rng.randi_range(0, 5), false)
		if rng.randf() < 0.3:
			gun.mods.stock = InvItem.create("stock_m500_pg")
		if rng.randf() < 0.25:
			gun.mods.side_saddle = InvItem.create("saddle_m500")
	return gun


## How you aim the gun: through an optic if one is mounted, else the iron sights.
## {kind: "optic"/"irons"/"none", part (optic id), magnification, fov, reticle,
##  eye (where your eye goes, gun space: the aimed pose puts the camera there)}.
static func sight(gun: InvItem) -> Dictionary:
	var iron_eye: Vector3 = -(view_pose(gun).aim as Vector3)
	var w := weapon(gun.def.weapon_id)
	# iron_zoom: a gun whose iron sights magnify more than the usual 1.5x (the Kar98k's,
	# matched to the user's sight picture).
	var out := {kind = "irons", part = "", magnification = float(w.get("iron_zoom", 1.0)), fov = 0.0, reticle = {}, eye = iron_eye}
	var has_rear := bool(w.get("irons", true))
	if w.get("slots", {}).has("rear_sight"):
		has_rear = gun.mods.has("rear_sight") or (gun.mods.has("upper_rail") and part(gun.mods.upper_rail.def.part_id).type == "rsight_m4")
	for e: Dictionary in walk(gun):
		var it: InvItem = e.item
		if it.def.part_id == "":
			continue
		var p := part(it.def.part_id)
		if p.get("type", "") != "optic" and not p.get("optic", false):
			continue
		var at: Vector3 = slots_of(e.owner).get(e.slot, {}).get("at", Vector3.ZERO)
		var y: float = at.y + float(p.get("axis_h", 0.04))
		var eye := Vector3(0.0, y, iron_eye.z)
		if p.has("eye_relief"):
			# Keep the eyepiece past the camera's near plane (0.05 m) so it never clips.
			eye.z = at.z + float(p.get("ocular_z", 0.0)) + maxf(float(p.eye_relief), 0.065)
		var out_o := {kind = "optic", part = it.def.part_id, magnification = float(p.get("magnification", 1.0)),
			fov = float(p.get("fov", 0.0)), reticle = p.get("reticle", {}), eye = eye, view_radius = float(p.get("view_radius", 0.0))}
		if p.has("zoom"):
			# Variable power: the setting lives on the scope item (meta "power").
			var z: Vector2 = p.zoom
			var power := clampf(float(it.get_meta("power", z.x)), z.x, z.y)
			out_o.merge({magnification = power, fov = float(p.fov_x1) / power, zoom = z, item = it}, true)
		return out_o
	if not has_rear:
		out.kind = "none"           # front post only: you can point it, not really aim it
	return out


## The powers a variable scope clicks through (min to max, evenly in ratio: 3.5x-10x
## gives 3.5, 4.4, 5.4, 6.8, 8.1, 10).
static func zoom_steps(z: Vector2) -> Array[float]:
	var out: Array[float] = []
	for i in 6:
		out.append(snappedf(z.x * pow(z.y / z.x, i / 5.0), 0.1))
	return out


## Everything that the parts add up to.
static func stats(gun: InvItem) -> Dictionary:
	var w := weapon(gun.def.weapon_id)
	var st := {
		weight = float(w.get("weight", 0.0)), ergo = float(w.get("ergo", 50)), recoil = float(w.get("recoil", 1.0)),
		barrel_in = float(w.get("barrel_in", 5.0)), loudness = 1.0, loudness_sub = 1.0, ads = 1.0, glow = false, light = {}, length = 0.0, flash_scale = 1.0,
		flash = true, sound = String(w.get("sound", "")), size = w.get("size", Vector2i(1, 1)), caliber = String(w.get("caliber", "")),
		moa = float(w.get("moa", 3.0)), working = true, missing = [], magnification = 1.0,
	}
	var recoil_frac := 0.0
	for e: Dictionary in walk(gun):
		var it: InvItem = e.item
		if it.def.is_mag():
			continue
		var p := part_of(it)
		st.weight += float(p.get("weight", 0.0))
		st.ergo += float(p.get("ergo", 0.0))
		recoil_frac += float(p.get("recoil", 0.0))
		if p.has("barrel_in"):
			st.barrel_in = p.barrel_in
		st.loudness *= float(p.get("loudness", 1.0))
		st.loudness_sub *= float(p.get("loudness_sub", p.get("loudness", 1.0)))
		st.flash_scale *= float(p.get("flash_scale", 1.0))
		st.ads *= float(p.get("ads", 1.0))
		st.glow = st.glow or p.get("glow", false)
		if p.has("light"):
			st.light = p.light
		st.magnification = maxf(st.magnification, float(p.get("magnification", 1.0)))
		st.length += float(p.get("length", 0.0))
		if not p.get("flash", true):
			st.flash = false
		if p.has("sound"):
			st.sound = p.sound
		st.size += p.get("size_add", Vector2i.ZERO)
	st.recoil *= maxf(0.3, 1.0 + recoil_frac)
	st.ergo = clampf(st.ergo, 0.0, 100.0)
	# A required slot left empty: the gun doesn't work.
	for e: Dictionary in [{item = gun}] + walk(gun):
		var owner: InvItem = e.item
		var sl := slots_of(owner)
		for sn: String in sl:
			if sl[sn].get("required", false) and not owner.mods.has(sn):
				st.working = false
				st.missing.append(sn)
	return st


## Muzzle velocity multiplier for a barrel length, for a calibre's standard load.
## Each load knows its own reference barrel and fps-per-inch (AmmoType.velocity_factor):
## pistol calibres gain ~1.8% per inch around 5 in, 5.56 loses ~35 fps per inch under 20 in.
static func velocity_factor(barrel_in: float, caliber := ".45 ACP") -> float:
	var loads := AmmoDB.all_for(caliber)
	if loads.is_empty():
		return 1.0
	return loads[0].velocity_factor(barrel_in)


# ------------------------------------------------------------------ models

## Build the visual of a weapon's parts on its model `root` (an instance of its scene).
## Removes earlier part visuals first. Returns {muzzle: Node3D, light: Node3D or null}.
static func assemble(gun: InvItem, root: Node3D, layer := 1) -> Dictionary:
	for n in root.find_children("Part_*", "", true, false):
		n.get_parent().remove_child(n)
		n.queue_free()
	var model := root.get_child(0) as Node3D if root.get_child_count() > 0 else root
	var out := {muzzle = root.find_child("Muzzle", true, false), light = null, optic = null}
	# Parts that are pieces of the gun's own model (the M4's carry handle): shown only while mounted.
	var mounted := {}
	for e: Dictionary in walk(gun):
		mounted[(e.item as InvItem).def.part_id] = e.item
	var fits := _part_types_for(gun)
	for pid: String in PARTS:
		if not String(PARTS[pid].get("type", "")) in fits:
			continue        # another gun's part (the MP5 has a "Barrel" and a "Stock" too)
		var mns = PARTS[pid].get("model_node", [])
		for mn: String in ([mns] if mns is String else mns):
			var n := root.find_child(mn, true, false) as Node3D
			if n == null:
				continue
			if PARTS[pid].get("model_mesh_only", false) and n is GeometryInstance3D:
				# Parts ride on this node (the forend): keep it, just stop drawing its mesh.
				(n as GeometryInstance3D).layers = layer if mounted.has(pid) else 0
			else:
				n.visible = mounted.has(pid)
		# A folding stock: one node folded, another pulled out.
		if PARTS[pid].has("fold"):
			var out_on := mounted.has(pid) and is_extended(mounted[pid])
			var folded := root.find_child(String(PARTS[pid].get("model_node", "")), true, false) as Node3D
			var opened := root.find_child(String(PARTS[pid].fold.get("model_node", "")), true, false) as Node3D
			if folded:
				folded.visible = mounted.has(pid) and not out_on
			if opened:
				opened.visible = out_on
	# Nothing on the muzzle thread: the flash comes from the end of the barrel.
	var marker := out.muzzle as Node3D
	if marker:
		if not marker.has_meta("rest_z"):
			marker.set_meta("rest_z", marker.position.z)
		marker.position.z = marker.get_meta("rest_z")
		var ms: Dictionary = slots_of(gun).get("muzzle", {})
		if ms.has("bare_z") and not gun.mods.has("muzzle"):
			marker.position.z = float(ms.bare_z)
		for e: Dictionary in walk(gun):
			var pm := part((e.item as InvItem).def.part_id)
			if pm.has("muzzle_z"):
				marker.position.z = float(pm.muzzle_z)
	_attach(gun, gun, root, model, Vector3.ZERO, layer, out)
	# An optic built into the gun (the AUG's scope) is a node of the gun's own model.
	if out.get("optic") == null:
		for e: Dictionary in walk(gun):
			var bp := part((e.item as InvItem).def.part_id)
			if bp.get("optic", false) and bp.has("model_node"):
				out.optic = root.find_child(String(bp.model_node), true, false)
	# Folding iron sights on the gun's own model (the SCAR's): the rear folds forward, the
	# front back, flat on the rail while an optic is up.
	for leaf_node in root.find_children("SightLeaf*", "", true, false):
		var lf := leaf_node as Node3D
		if not lf.has_meta("rest_x"):
			lf.set_meta("rest_x", lf.rotation.x)
		var fold := -PI * 0.5 if String(lf.name).ends_with("Rear") else PI * 0.5
		lf.rotation.x = float(lf.get_meta("rest_x")) + (fold if out.optic else 0.0)
	# A flip-up rear sight lies folded flat (backwards) while an optic is up.
	var leaf := root.find_child("Part_buis_rear", true, false)
	if leaf:
		var pivot := leaf.find_child("Leaf", true, false) as Node3D
		if pivot:
			pivot.rotation.x = -PI * 0.5 if out.optic else 0.0
	_apply_finish(gun, root)
	return out


## Repaint a gun's metal in its special finish.
static func _apply_finish(gun: InvItem, root: Node3D) -> void:
	if not FINISHES.has(gun.finish()):
		return
	var fin: Dictionary = FINISHES[gun.finish()]
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if m == null:
				continue
			var n := m.resource_name.to_lower()
			if not fin.on.any(func(w): return n.contains(w)) or fin.off.any(func(w): return n.contains(w)):
				continue
			var key := "%s/%d" % [gun.finish(), m.get_instance_id()]
			if not _finished.has(key):
				var g := m.duplicate() as BaseMaterial3D
				# (A textured one keeps its engraving, and its steel grey, under the gold: brighter to match.)
				g.albedo_color = fin.color if m.albedo_texture == null else Color(fin.color.r * 1.7, fin.color.g * 1.7, fin.color.b * 1.7)
				g.metallic = fin.metallic
				g.roughness = fin.roughness
				_finished[key] = g
			mi.set_surface_override_material(s, _finished[key])


static func _attach(gun: InvItem, owner: InvItem, root: Node3D, model: Node3D, base: Vector3, layer: int, out: Dictionary) -> void:
	var sl := slots_of(owner)
	for sn: String in owner.mods:
		var it: InvItem = owner.mods[sn]
		var s: Dictionary = sl.get(sn, {})
		if it.def.is_mag():
			continue
		var p := part(it.def.part_id)
		var parent_node: Node3D = model
		if s.has("parent"):
			var pn := root.find_child(s.parent, true, false) as Node3D
			if pn:
				parent_node = pn
		var at: Vector3 = base + (s.get("at", Vector3.ZERO) as Vector3)
		var scene_path: String = p.get("scene", "")
		if p.get("model_node", null) is String and root.find_child(String(p.model_node), true, false) != null:
			scene_path = ""         # this gun was built with it: the model's own node shows instead
		if scene_path != "" and ResourceLoader.exists(scene_path):
			var inst: Node3D = (load(scene_path) as PackedScene).instantiate()
			inst.name = "Part_" + it.def.part_id
			parent_node.add_child(inst)
			# Parts on a moving model node (the slide) are modelled in gun space: undo that node's rest offset.
			inst.position = (at if p.get("on_mount", false) else Vector3.ZERO)
			inst.rotation.z = float(s.get("roll", 0.0))     # a side rail: the part turned onto its side
			_layers(inst, layer)
			if p.has("light"):
				var spot := SpotLight3D.new()
				spot.name = "Part_beam"
				spot.light_color = Color(1.0, 0.96, 0.86)
				spot.light_energy = p.light.energy
				spot.spot_range = p.light.range
				spot.spot_angle = p.light.angle
				spot.spot_attenuation = 1.2
				spot.shadow_enabled = false
				spot.visible = false
				spot.position = p.get("beam_at", Vector3(0, -0.017, -0.045))
				inst.add_child(spot)
				out.light = spot
			if p.get("type", "") == "optic":
				out.optic = inst
			if float(p.get("length", 0.0)) > 0.0:
				var tip := Node3D.new()
				tip.name = "Part_muzzle"
				tip.position = Vector3(0, 0, -float(p.length))
				inst.add_child(tip)
				out.muzzle = tip
		_attach(gun, it, root, model, at, layer, out)


static func _layers(n: Node, layer: int) -> void:
	if n is GeometryInstance3D:
		n.layers = layer
	for c in n.get_children():
		_layers(c, layer)
