class_name ItemDB
extends RefCounted
## Every item that can sit in a grid: gear (wrapping GearDB), magazines,
## loose rounds (one per AmmoType) and loot.

const ICONS := "res://assets/icons/%s.png"
const CASE_POWDER_KG := {".45 ACP": 0.0063, "5.56 NATO": 0.0086, "12 gauge": 0.0125, ".50 AE": 0.0096, ".44 Magnum": 0.009, ".44 Special": 0.0075,
	"5.7x28mm": 0.004, "4.6x30mm": 0.0045}   ## Case (or hull + wad) + powder + primer, added to the projectile weight.

static var _defs: Dictionary = {}


static func get_def(id: String) -> ItemDef:
	_ensure()
	return _defs.get(id)


static func all() -> Array[ItemDef]:
	_ensure()
	var out: Array[ItemDef] = []
	for d: ItemDef in _defs.values():
		out.append(d)
	return out


static func round_weight(a: AmmoType) -> float:
	return a.payload_kg() + float(CASE_POWDER_KG.get(a.caliber, 0.0063))


static func _ensure() -> void:
	if not _defs.is_empty():
		return
	var C := ItemDef.Category
	# Wearables: footprint when stored (folded / packed) and short names are in GearDB.
	for g: GearItem in GearDB.all():
		var d := _add(g.id, g.display_name, GearDB.SHORTS.get(g.id, _short(g.display_name)), C.GEAR, GearDB.STORED.get(g.id, Vector2i(2, 2)), g.weight_kg, 1, g.value, g.description)
		d.gear_id = g.id
	# Armour plates (10 x 12 in), one per NIJ level: they go in a carrier's plate pockets.
	for pid: String in Armor.PLATES:
		var pl: Dictionary = Armor.PLATES[pid]
		var pd := _add(pid, pl.name, pl.short, C.ARMOR, Vector2i(2, 3), pl.kg, 1, pl.value, pl.desc)
		pd.plate_level = pl.level
	# Magazine.
	var mag := _add("mag_1911", "1911 magazine (7 rd)", "Mag", C.MAGAZINE, Vector2i(1, 1), 0.12, 1, 25,
		"Single-stack .45 ACP. Drop loose rounds on it to load.")
	mag.mag_capacity = 7
	mag.caliber = ".45 ACP"
	mag.mag_family = "mag_1911"
	var mag8 := _add("mag_1911_8", "1911 magazine (8 rd)", "Mag 8", C.MAGAZINE, Vector2i(1, 1), 0.13, 1, 35,
		"Extended-follower 8-rounder. Same well, one more round.")
	mag8.mag_capacity = 8
	mag8.caliber = ".45 ACP"
	mag8.mag_family = "mag_1911"
	mag8.icon_path = ICONS % "mag_1911"
	var stanag := _add("mag_stanag", "STANAG magazine (30 rd)", "30rd", C.MAGAZINE, Vector2i(1, 2), 0.117, 1, 20,
		"Aluminium 30-round 5.56 magazine, tan follower. Fits the M4 and any STANAG rifle.")
	stanag.mag_capacity = 30
	stanag.caliber = "5.56 NATO"
	stanag.mag_family = "stanag"
	stanag.scene_path = "res://assets/weapons/stanag/stanag.glb"
	# AKM: the 30-round steel magazine (ribbed sides, a rock-in lug at the front).
	var akmag := _add("mag_akm", "AK magazine (30 rd)", "30rd", C.MAGAZINE, Vector2i(1, 2), 0.33, 1, 25,
		"Steel 30-round 7.62x39 magazine, curved, ribbed down the sides. Fits any AK in 7.62x39.")
	akmag.mag_capacity = 30
	akmag.caliber = "7.62x39"
	akmag.mag_family = "ak_762"
	akmag.scene_path = "res://assets/weapons/akm/akm_mag.glb"
	# UMP45: the 25-round polymer magazine (straight, translucent witness strip).
	var umag := _add("mag_ump45", "UMP45 magazine (25 rd)", "25rd", C.MAGAZINE, Vector2i(1, 2), 0.15, 1, 25,
		"Polymer 25-round .45 ACP magazine for the UMP45, double stack, a see-through strip down the side.")
	umag.mag_capacity = 25
	umag.caliber = ".45 ACP"
	umag.mag_family = "ump_45"
	umag.scene_path = "res://assets/weapons/ump45/ump45_mag.glb"
	# MP40: the 32-round stick.
	var m40 := _add("mag_mp40", "MP40 magazine (32 rd)", "32rd", C.MAGAZINE, Vector2i(1, 2), 0.37, 1, 35,
		"Steel 32-round 9mm stick magazine for the MP40: double column, single feed, two ribs pressed down each side.")
	m40.mag_capacity = 32
	m40.caliber = "9x19mm"
	m40.mag_family = "mp40_9mm"
	m40.scene_path = "res://assets/weapons/mp40/mp40_mag.glb"
	# Thompson M1A1: the 30-round stick, and the shorter 20-round one.
	var tmag := _add("mag_thompson", "Thompson magazine (30 rd)", "30rd", C.MAGAZINE, Vector2i(1, 2), 0.45, 1, 30,
		"Steel 30-round .45 ACP stick magazine for the Thompson, double column, a rib on each side.")
	tmag.mag_capacity = 30
	tmag.caliber = ".45 ACP"
	tmag.mag_family = "thompson_45"
	tmag.scene_path = "res://assets/weapons/thompson/thompson_mag.glb"
	var tmag20 := _add("mag_thompson_20", "Thompson magazine (20 rd)", "20rd", C.MAGAZINE, Vector2i(1, 2), 0.35, 1, 20,
		"Steel 20-round .45 ACP stick magazine for the Thompson: shorter, easier to carry.")
	tmag20.mag_capacity = 20
	tmag20.caliber = ".45 ACP"
	tmag20.mag_family = "thompson_45"
	tmag20.scene_path = "res://assets/weapons/thompson/thompson_mag20.glb"
	# Steyr AUG: its own translucent polymer magazines, 30 and 42 rounds.
	var augmag := _add("mag_aug", "AUG magazine (30 rd)", "30rd", C.MAGAZINE, Vector2i(1, 2), 0.13, 1, 30,
		"Translucent polymer 30-round 5.56 magazine for the Steyr AUG: you can see how many are left.")
	augmag.mag_capacity = 30
	augmag.caliber = "5.56 NATO"
	augmag.mag_family = "aug_556"
	augmag.scene_path = "res://assets/weapons/aug/aug_mag.glb"
	var augmag42 := _add("mag_aug_42", "AUG magazine (42 rd)", "42rd", C.MAGAZINE, Vector2i(1, 3), 0.17, 1, 45,
		"The long 42-round AUG magazine, made for the light machine gun version. Fits any AUG.")
	augmag42.mag_capacity = 42
	augmag42.caliber = "5.56 NATO"
	augmag42.mag_family = "aug_556"
	augmag42.scene_path = "res://assets/weapons/aug/aug_mag42.glb"
	# Saiga-12K: the 8-round polymer box magazine for 12 gauge shells.
	var smag := _add("mag_saiga", "Saiga-12 magazine (8 rd)", "8rd", C.MAGAZINE, Vector2i(1, 2), 0.32, 1, 45,
		"Polymer 8-round box magazine for the Saiga-12: 2.75 in 12 gauge shells, double stack, rocks in like an AK magazine.")
	smag.mag_capacity = 8
	smag.caliber = "12 gauge"
	smag.mag_family = "saiga_12"
	smag.scene_path = "res://assets/weapons/saiga/saiga_mag.glb"
	# StG 44: the 30-round curved steel magazine.
	var stgmag := _add("mag_stg44", "StG 44 magazine (30 rd)", "30rd", C.MAGAZINE, Vector2i(1, 2), 0.29, 1, 40,
		"Curved 30-round steel magazine for the StG 44, 7.92x33 Kurz, double column, ribs pressed down the sides.")
	stgmag.mag_capacity = 30
	stgmag.caliber = "7.92x33 Kurz"
	stgmag.mag_family = "stg44_792"
	stgmag.scene_path = "res://assets/weapons/stg44/stg44_mag.glb"
	# M14: the 20-round steel box magazine, and a 10-round one.
	var m14mag := _add("mag_m14", "M14 magazine (20 rd)", "20rd", C.MAGAZINE, Vector2i(1, 2), 0.5, 1, 20,
		"Steel 20-round 7.62x51mm box magazine for the M14, double column, a rib down each side.")
	m14mag.mag_capacity = 20
	m14mag.caliber = ".308 Win"
	m14mag.mag_family = "m14_762"
	m14mag.scene_path = "res://assets/weapons/m14/m14_mag.glb"
	var m14mag10 := _add("mag_m14_10", "M14 magazine (10 rd)", "10rd", C.MAGAZINE, Vector2i(1, 1), 0.3, 1, 10,
		"Steel 10-round 7.62x51mm magazine for the M14: shorter, easier to shoot prone with.")
	m14mag10.mag_capacity = 10
	m14mag10.caliber = ".308 Win"
	m14mag10.mag_family = "m14_762"
	m14mag10.scene_path = "res://assets/weapons/m14/m14_mag10.glb"
	# PPSh-41: the 71-round drum (loaded a round at a time through its cover, slow) and the
	# curved 35-round box, both 7.62x25 Tokarev. The drum first: enemies carry it.
	var ppdrum := _add("mag_ppsh_71", "PPSh drum (71 rd)", "71rd", C.MAGAZINE, Vector2i(2, 2), 1.05, 1, 45,
		"The PPSh-41's stamped steel drum: 71 rounds of 7.62x25 in a spiral, wound up by a key on its cover. Heavy and slow to fill.")
	ppdrum.mag_capacity = 71
	ppdrum.caliber = "7.62x25 Tokarev"
	ppdrum.mag_family = "ppsh_762t"
	ppdrum.scene_path = "res://assets/weapons/ppsh/ppsh_drum.glb"
	var ppbox := _add("mag_ppsh_35", "PPSh box magazine (35 rd)", "35rd", C.MAGAZINE, Vector2i(1, 2), 0.32, 1, 25,
		"Curved 35-round steel box for the PPSh-41 (from 1942): half the drum's rounds, a third of its weight, quicker to change.")
	ppbox.mag_capacity = 35
	ppbox.caliber = "7.62x25 Tokarev"
	ppbox.mag_family = "ppsh_762t"
	ppbox.scene_path = "res://assets/weapons/ppsh/ppsh_stick.glb"
	# FN FAL: the 20-round steel box magazine (metric pattern), its own family.
	var falmag := _add("mag_fal", "FAL magazine (20 rd)", "20rd", C.MAGAZINE, Vector2i(1, 2), 0.25, 1, 25,
		"Steel 20-round 7.62x51mm magazine for the FN FAL (metric pattern): straight, pressed side panels. M14 magazines don't fit.")
	falmag.mag_capacity = 20
	falmag.caliber = ".308 Win"
	falmag.mag_family = "fal_762"
	falmag.scene_path = "res://assets/weapons/fal/fal_mag.glb"
	# M1 Garand: the 8-round en-bloc clip (it goes into the gun with the rounds, and flies
	# out empty after the last shot).
	var gclip := _add("clip_garand", "M1 Garand en-bloc clip (8 rd)", "8rd", C.MAGAZINE, Vector2i(1, 1), 0.02, 1, 4,
		"Spring-steel en-bloc clip for the M1 Garand: 8 rounds of .30-06 held in two staggered columns. Push it down into the open action and the bolt slams home; it pings out empty after the 8th shot.")
	gclip.mag_capacity = 8
	gclip.caliber = ".30-06"
	gclip.mag_family = "garand_clip"
	gclip.scene_path = "res://assets/weapons/garand/garand_clip.glb"
	# The Mossberg 500's tube: part of the gun (it can't come off), 5 shells, any mix of loads.
	var tube := _add("tube_m500", "Magazine tube (5 shells)", "Tube", C.MAGAZINE, Vector2i(1, 1), 0.0, 1, 0,
		"Under the barrel. Load it a shell at a time: the last one in comes out first.")
	tube.mag_capacity = 5
	tube.caliber = "12 gauge"
	tube.mag_family = "tube_m500"
	tube.mag_tube = true
	# The Marlin 1894's tube under the barrel: part of the gun, 9 rounds of .357 (or .38).
	var mtube := _add("tube_1894", "Magazine tube (9 rounds)", "Tube", C.MAGAZINE, Vector2i(1, 1), 0.0, 1, 0,
		"Under the barrel. Push rounds in through the loading gate one at a time: the last one in comes out first.")
	mtube.mag_capacity = 9
	mtube.caliber = ".357 Magnum"
	mtube.mag_family = "tube_1894"
	mtube.mag_tube = true
	# The Winchester 1897's tube: part of the gun, 5 shells.
	var wtube := _add("tube_m1897", "Magazine tube (5 shells)", "Tube", C.MAGAZINE, Vector2i(1, 1), 0.0, 1, 0,
		"Under the barrel. Load it a shell at a time through the loading port: the last one in comes out first.")
	wtube.mag_capacity = 5
	wtube.caliber = "12 gauge"
	wtube.mag_family = "tube_m1897"
	wtube.mag_tube = true
	# The Benelli M4's tube (the 7-shell extension): part of the gun too.
	var btube := _add("tube_benelli", "Magazine tube (7 shells)", "Tube", C.MAGAZINE, Vector2i(1, 1), 0.0, 1, 0,
		"Under the barrel. Load it a shell at a time: the last one in comes out first.")
	btube.mag_capacity = 7
	btube.caliber = "12 gauge"
	btube.mag_family = "tube_benelli"
	btube.mag_tube = true
	# Remington 700: the internal box under the action (hinged floorplate), 4 rounds.
	var box := _add("box_r700", "Internal magazine (4 rounds)", "Box", C.MAGAZINE, Vector2i(1, 1), 0.0, 1, 0,
		"Under the action. Load it a round at a time through the open bolt: the last one in comes out first.")
	box.mag_capacity = 4
	box.caliber = ".308 Win"
	box.mag_family = "box_r700"
	box.mag_tube = true
	# Kar98k: the staggered box inside the stock, 5 rounds, filled off a stripper clip
	# through the open bolt (or a round at a time).
	var kbox := _add("box_k98", "Internal magazine (5 rounds)", "Box", C.MAGAZINE, Vector2i(1, 1), 0.0, 1, 0,
		"Inside the stock. With the bolt open and the box empty, five of one load go in at once off a stripper clip; otherwise a round at a time. The last one in comes out first.")
	kbox.mag_capacity = 5
	kbox.caliber = "7.92x57 Mauser"
	kbox.mag_family = "box_k98"
	kbox.mag_tube = true
	# Colt Python: the cylinder (part of the gun), six chambers, .357 Magnum (.38 Special
	# fits). Fired cases stay in it until you swing it out.
	var cylr := _add("cyl_python", "Cylinder (6 rounds)", "Cyl", C.MAGAZINE, Vector2i(1, 1), 0.0, 1, 0,
		"Six chambers. Swing it out to punch out the empties and load: a speedloader, or a round at a time.")
	cylr.mag_capacity = 6
	cylr.caliber = ".357 Magnum"
	cylr.mag_family = "cyl_python"
	cylr.mag_tube = true
	# A speedloader: six rounds held round a knob, dropped into the cylinder all at once.
	var sl := _add("speedloader_357", "Speedloader (.357 / .38)", "Speedldr", C.MAGAZINE, Vector2i(1, 1), 0.03, 1, 25,
		"Holds six .357 Magnum or .38 Special rounds for the Python: twist the knob and they drop into the cylinder together. Drop loose rounds on it to fill it.")
	sl.mag_capacity = 6
	sl.caliber = ".357 Magnum"
	sl.mag_family = "speedloader_357"
	sl.mag_tube = true
	sl.scene_path = "res://assets/weapons/python/speedloader_357.glb"
	# MP5: curved 30-round steel magazine, 9x19mm.
	var mp5mag := _add("mag_mp5", "MP5 magazine (30 rd)", "30rd", C.MAGAZINE, Vector2i(1, 2), 0.17, 1, 40,
		"Curved steel 30-round 9mm magazine for the MP5.")
	mp5mag.mag_capacity = 30
	mp5mag.caliber = "9x19mm"
	mp5mag.mag_family = "mp5_9mm"
	mp5mag.scene_path = "res://assets/weapons/mp5/mp5_mag.glb"
	# Glock 30: the 10-round double-stack .45, and the Glock 21's 13-rounder (same family,
	# longer: it sticks out under the G30's short grip).
	# Glock 9mm (the Glock 18): the flush 17-rounder, the same with a +2 extension, the 33-round stick.
	for g in [["mag_g17", "Glock 17 magazine (17 rd)", "17rd", Vector2i(1, 1), 0.075, 17, 30, "Glock 9mm magazine, 17 rounds, flush with the grip."],
			["mag_g17_19", "Glock 17 magazine +2 (19 rd)", "19rd", Vector2i(1, 1), 0.085, 19, 40, "Glock 9mm 17-round magazine with a +2 floor plate extension: 19 rounds, an inch out of the grip."],
			["mag_g17_33", "Glock 33-round magazine", "33rd", Vector2i(1, 2), 0.13, 33, 60, "Glock's 9mm stick magazine: 33 rounds, about 3.7 in out of the grip. Made for the Glock 18."]]:
		var gm := _add(g[0], g[1], g[2], C.MAGAZINE, g[3], g[4], 1, g[6], g[7])
		gm.mag_capacity = g[5]
		gm.caliber = "9x19mm"
		gm.mag_family = "glock_9mm"
		gm.scene_path = "res://assets/weapons/glock18/%s.glb" % g[0]
	var g30mag := _add("mag_g30", "Glock 30 magazine (10 rd)", "10rd", C.MAGAZINE, Vector2i(1, 1), 0.07, 1, 30,
		"Polymer-over-steel 10-round .45 ACP magazine for the Glock 30. Drop loose rounds on it to load.")
	g30mag.mag_capacity = 10
	g30mag.caliber = ".45 ACP"
	g30mag.mag_family = "glock_45"
	g30mag.scene_path = "res://assets/weapons/glock30/mag_g30.glb"
	var g21mag := _add("mag_g21", "Glock 21 magazine (13 rd)", "13rd", C.MAGAZINE, Vector2i(1, 2), 0.085, 1, 40,
		"The full-size Glock 21's 13-round .45 magazine. Fits the Glock 30 too and sticks out 0.7 in under its grip: three more rounds, somewhere for your little finger.")
	g21mag.mag_capacity = 13
	g21mag.caliber = ".45 ACP"
	g21mag.mag_family = "glock_45"
	g21mag.scene_path = "res://assets/weapons/glock30/mag_g21.glb"
	# Beretta M9: the 15-round double-stack 9mm, and a 20-round extended one (same family,
	# longer: it sticks out under the grip).
	var m9mag := _add("mag_m9", "M9 magazine (15 rd)", "15rd", C.MAGAZINE, Vector2i(1, 1), 0.08, 1, 30,
		"Blued steel 15-round 9mm magazine for the Beretta M9. Drop loose rounds on it to load.")
	m9mag.mag_capacity = 15
	m9mag.caliber = "9x19mm"
	m9mag.mag_family = "beretta_9"
	m9mag.scene_path = "res://assets/weapons/m9/mag_m9.glb"
	var m9mag20 := _add("mag_m9_20", "M9 extended magazine (20 rd)", "20rd", C.MAGAZINE, Vector2i(1, 2), 0.1, 1, 45,
		"A 20-round 9mm magazine for the Beretta M9. Sticks out an inch under the grip: five more rounds.")
	m9mag20.mag_capacity = 20
	m9mag20.caliber = "9x19mm"
	m9mag20.mag_family = "beretta_9"
	m9mag20.scene_path = "res://assets/weapons/m9/mag_m9_20.glb"
	# MAC-10: straight 30-round .45 box (the M3 Grease Gun's), up through the grip.
	var macmag := _add("mag_mac10", "MAC-10 magazine (30 rd)", "30rd", C.MAGAZINE, Vector2i(1, 2), 0.25, 1, 45,
		"Straight steel 30-round .45 ACP magazine for the MAC-10. Drop loose rounds on it to load.")
	macmag.mag_capacity = 30
	macmag.caliber = ".45 ACP"
	macmag.mag_family = "mac10_45"
	macmag.scene_path = "res://assets/weapons/mac10/mac10_mag.glb"
	# --- The movie classics and the modern oddballs.
	# Desert Eagle: single-stack 7 rounds of .50 AE.
	_mag("mag_deagle", "Desert Eagle magazine (7 rd)", "7rd", Vector2i(1, 1), 0.15, 60, 7, ".50 AE", "deagle_50", "deagle/deagle_mag",
		"Single-stack steel 7-round magazine for the Desert Eagle in .50 AE. Drop loose rounds on it to load.")
	# Model 29: its cylinder (part of the gun) and a speedloader.
	var cyl44 := _mag("cyl_m29", "Cylinder (6 rounds)", "Cyl", Vector2i(1, 1), 0.0, 0, 6, ".44 Magnum", "cyl_m29", "",
		"Six chambers. Swing it out to punch out the empties and load: a speedloader, or a round at a time.")
	cyl44.mag_tube = true
	var sl44 := _mag("speedloader_44", "Speedloader (.44)", "Speedldr", Vector2i(1, 1), 0.035, 30, 6, ".44 Magnum", "speedloader_44", "m29/speedloader_44",
		"Holds six .44 Magnum or .44 Special rounds for the Model 29: twist the knob and they drop into the cylinder together. Drop loose rounds on it to fill it.")
	sl44.mag_tube = true
	# Uzi and TEC-9: 32-round 9mm sticks (not the same magazine).
	_mag("mag_uzi", "Uzi magazine (32 rd)", "32rd", Vector2i(1, 2), 0.22, 40, 32, "9x19mm", "uzi_9mm", "uzi/uzi_mag",
		"Steel 32-round 9mm magazine for the Uzi: double column, goes up through the grip.")
	_mag("mag_tec9", "TEC-9 magazine (32 rd)", "32rd", Vector2i(1, 2), 0.2, 35, 32, "9x19mm", "tec9_9mm", "tec9/tec9_mag",
		"Steel 32-round 9mm magazine for the TEC-9. It hangs a long way under the gun: your other hand goes round it.")
	# MP7: 40 rounds of 4.6x30mm.
	_mag("mag_mp7", "MP7 magazine (40 rd)", "40rd", Vector2i(1, 2), 0.12, 70, 40, "4.6x30mm", "mp7_46", "mp7/mp7_mag",
		"Polymer-and-steel 40-round 4.6x30mm magazine for the MP7. Goes up through the grip and sticks out well below it.")
	# The Glock 21 magazine with the 25-round extension the Vector was sold with (it fits the Glocks too).
	_mag("mag_g21_25", "Glock 21 magazine, extended (25 rd)", "25rd", Vector2i(1, 2), 0.11, 80, 25, ".45 ACP", "glock_45", "vector/mag_g21_25",
		"A Glock 21 magazine with a long extension: 25 rounds of .45 ACP. Made for the Vector; fits a .45 Glock too.")
	# P90: 50 rounds lying flat along the top of the gun.
	_mag("mag_p90", "P90 magazine (50 rd)", "50rd", Vector2i(1, 2), 0.17, 90, 50, "5.7x28mm", "p90_57", "p90/p90_mag",
		"Translucent 50-round 5.7x28mm magazine for the P90. It lies along the top of the gun; the rounds turn a quarter turn as they feed.")
	# FAMAS: its own straight 25-round magazine.
	_mag("mag_famas", "FAMAS magazine (25 rd)", "25rd", Vector2i(1, 2), 0.15, 35, 25, "5.56 NATO", "famas_556", "famas/famas_mag",
		"Straight steel 25-round 5.56 magazine for the FAMAS F1. STANAG magazines don't fit.")
	# M60: a 100-round belt in its bandolier, hung on the side of the feed tray.
	_mag("belt_m60", "M60 belt, 100 rounds", "Belt", Vector2i(2, 1), 0.3, 60, 100, ".308 Win", "m60_belt", "m60/m60_belt",
		"A hundred rounds of 7.62 in disintegrating links, in a cloth bandolier that hangs on the left of the M60. Drop loose rounds on it to link more in.")
	# SPAS-12: the tube under the barrel, 8 shells; the sawed-off: its two chambers.
	var stube := _mag("tube_spas", "Magazine tube (8 shells)", "Tube", Vector2i(1, 1), 0.0, 0, 8, "12 gauge", "tube_spas", "",
		"Under the barrel. Load it a shell at a time: the last one in comes out first.")
	stube.mag_tube = true
	var chambers := _mag("chambers_sawedoff", "Chambers (2 shells)", "2", Vector2i(1, 1), 0.0, 0, 2, "12 gauge", "chambers_sawedoff", "",
		"The two barrels. Break it open to pull the empties and drop two more in.")
	chambers.mag_tube = true
	# Weapons and attachments come from WeaponDB. Weight here is the bare weapon/part;
	# InvItem.weight() adds everything mounted on it.
	for wid: String in WeaponDB.WEAPONS:
		var w: Dictionary = WeaponDB.WEAPONS[wid]
		var d := _add(wid, w.name, w.get("short", w.name.split(" ")[-1] if w.name.length() > 8 else w.name), C.WEAPON, w.size, w.weight, 1, w.get("value", 100), w.get("description", ""))
		d.weapon_id = wid
		d.weapon_slot = w.slot
		d.weapon_kind = w.kind
		d.caliber = w.get("caliber", "")
		d.scene_path = w.scene
	for pid: String in WeaponDB.PARTS:
		var p: Dictionary = WeaponDB.PARTS[pid]
		var d := _add(pid, p.name, _part_short(p), C.PART, p.get("size", Vector2i(1, 1)), p.weight, 1, p.get("value", 20), p.get("description", ""))
		d.part_id = pid
		d.scene_path = p.get("scene", "")
	# Loose rounds, one stack type per load (shotshells: 20 to a square).
	for a in AmmoDB.all_for(".45 ACP") + AmmoDB.all_for("5.56 NATO") + AmmoDB.all_for("12 gauge") + AmmoDB.all_for("9x19mm") + AmmoDB.all_for(".308 Win") + AmmoDB.all_for(".30-06") + AmmoDB.all_for("7.62x39") + AmmoDB.all_for("7.92x33 Kurz") + AmmoDB.all_for("7.92x57 Mauser") \
			+ AmmoDB.all_for("7.62x25 Tokarev") + AmmoDB.all_for(".357 Magnum") + AmmoDB.all_for(".38 Special") \
			+ AmmoDB.all_for(".44 Magnum") + AmmoDB.all_for(".44 Special") + AmmoDB.all_for(".50 AE") + AmmoDB.all_for("5.7x28mm") + AmmoDB.all_for("4.6x30mm"):
		var shell := a.caliber == "12 gauge"
		var r := _add(a.id, a.caliber + " " + a.display_name, a.short_name, C.AMMO, Vector2i(1, 1), round_weight(a), 20 if shell else 50, 2 if shell else 1,
			a.notes)
		r.ammo_id = a.id
		r.caliber = a.caliber
		var prefix: String = {"9x19mm": "ammo_9_", ".308 Win": "ammo_308_", ".30-06": "ammo_3006_", "7.62x39": "ammo_762_", "7.92x33 Kurz": "ammo_792k_", "7.92x57 Mauser": "ammo_792_", "7.62x25 Tokarev": "ammo_762t_"}.get(a.caliber, "ammo_")
		r.icon_path = ICONS % (prefix + a.short_name.to_lower().replace("+", "p").replace(" ", "_").replace("#", ""))
	# Loot.
	_add("ifak", "Trauma kit (IFAK)", "IFAK", C.MEDICAL, Vector2i(1, 1), 0.4, 1, 120, "Tourniquet, gauze, chest seal.")
	_add("medkit", "Car first aid kit", "Car kit", C.MEDICAL, Vector2i(2, 1), 0.6, 1, 60, "Bandages and a few pills.")
	_add("painkillers", "Painkillers", "Pills", C.MEDICAL, Vector2i(1, 1), 0.1, 1, 30, "Takes the edge off.")
	_add("bandage", "Gauze bandage", "Gauze", C.MEDICAL, Vector2i(1, 1), 0.06, 5, 12, "Stops ordinary bleeding. Quick, and five fit in a square.")
	_add("tourniquet", "Tourniquet", "TQ", C.MEDICAL, Vector2i(1, 1), 0.08, 1, 40, "Stops everything bleeding in one arm or leg, arteries too. Two seconds.")
	_add("hemostatic", "Clotting gauze", "Clot", C.MEDICAL, Vector2i(1, 1), 0.08, 1, 85, "Packed into a wound anywhere on the outside, it stops even an artery.")
	_add("chest_seal", "Chest seal kit", "Seal", C.MEDICAL, Vector2i(1, 1), 0.1, 1, 75, "Two seals and a needle for a hit lung: you can breathe and run again. It doesn't stop the bleeding inside.")
	_add("splint", "Splint", "Splint", C.MEDICAL, Vector2i(2, 1), 0.15, 1, 35, "Foam and aluminum. Holds a broken arm or leg well enough to keep going.")
	_add("surgical_kit", "Surgery kit", "Surgery", C.MEDICAL, Vector2i(2, 1), 0.9, 1, 450, "Clamps and sutures: the way to stop bleeding inside. 20 seconds without moving.")
	_add("saline", "Bag of saline", "Saline", C.MEDICAL, Vector2i(1, 1), 0.55, 1, 90, "Half a liter into a vein when you've lost blood. It only gets you back to 90%.")
	_add("medic_bag", "Medic's bag", "Medic", C.MEDICAL, Vector2i(2, 2), 0.4, 5, 90, "Five uses. Each one stops every bleed on the outside and mends 25 HP.")
	_add("ibuprofen", "Ibuprofen", "Ibu", C.MEDICAL, Vector2i(1, 1), 0.05, 1, 12, "Takes half the edge off, for five minutes.")
	_add("morphine", "Morphine injector", "Morph", C.MEDICAL, Vector2i(1, 1), 0.03, 1, 160, "No pain at all for five minutes. You get your breath back slower.")
	_add("epinephrine", "Adrenaline injector", "Epi", C.MEDICAL, Vector2i(1, 1), 0.03, 1, 110, "All your stamina back, and sprinting costs half for 45 seconds. Y in the inventory uses it.")
	_add("caffeine", "Caffeine pills", "Caff", C.MEDICAL, Vector2i(1, 1), 0.03, 1, 10, "You get your breath back a third faster for six minutes. Y in the inventory takes them.")
	_add("blood_bag", "Pint of your blood", "Blood", C.MEDICAL, Vector2i(1, 1), 0.55, 1, 0, "Your own, put by at the cabin. D-pad up when you're low gives it back: about 8 seconds. Nobody else wants it.")
	_add("water", "Water bottle", "Water", C.FOOD, Vector2i(1, 2), 0.6, 1, 10, "Half a liter.")
	_add("beans", "Canned beans", "Beans", C.FOOD, Vector2i(1, 1), 0.45, 1, 8, "Dinner.")
	_add("cash", "Roll of cash", "Cash", C.VALUABLE, Vector2i(1, 1), 0.1, 1, 500, "Bank loot.")
	_add("gold", "Gold bar (1 kg)", "Gold", C.VALUABLE, Vector2i(1, 1), 1.0, 1, 60000, "Small, valuable and heavy.")
	_add("docs", "Classified folder", "Docs", C.VALUABLE, Vector2i(1, 1), 0.3, 1, 2500, "Government building loot.")
	_add("gpu", "Graphics card", "GPU", C.TECH, Vector2i(2, 1), 1.0, 1, 800, "Office loot.")
	_add("laptop", "Laptop", "Laptop", C.TECH, Vector2i(3, 2), 2.2, 1, 400, "Office loot.")
	# Explosives.
	_add("c4_charge", "C4 breaching charge", "C4", C.EXPLOSIVE, Vector2i(1, 2), 0.35, 1, 450,
		"A 4 oz strip of C4 with a cap and a firing module. Hold A at a door to stick it on. Y here sets it: clacker (fire it with R2) or a 5 / 10 / 20 s timer.")
	_add("dynamite", "Dynamite", "TNT", C.EXPLOSIVE, Vector2i(1, 2), 0.19, 1, 150,
		"A stick of high-grade dynamite: 8 in of waxed red paper, about 0.25 kg of TNT's worth, a short safety fuse. Y to bring it up, hold R2 to strike a match and light it, let go to throw (hold L2 for underhand). About 6 s of fuse, burning from when it catches, in your hand or not. No fragments: deadly within a couple of yards, stuns and deafens further, breaks doors.")
	_add("m67", "M67 frag grenade", "M67", C.EXPLOSIVE, Vector2i(1, 1), 0.4, 1, 300,
		"6.5 oz of Comp B in a steel ball; ~2,000 fragments, deadly to 5 m, dangerous to 15. Y to bring it up, hold R2 to pull the pin, let go to throw (hold L2 for underhand). 4-5 s fuse from the throw.")


## A magazine (or a gun's own tube, cylinder or chambers).
static func _mag(id: String, name: String, short: String, size: Vector2i, kg: float, value: int, capacity: int, caliber: String, family: String,
		model: String, text: String) -> ItemDef:
	var d := _add(id, name, short, ItemDef.Category.MAGAZINE, size, kg, 1, value, text)
	d.mag_capacity = capacity
	d.caliber = caliber
	d.mag_family = family
	if model != "":
		d.scene_path = "res://assets/weapons/%s.glb" % model
	return d


static func _part_short(p: Dictionary) -> String:
	match String(p.type).split("_")[0]:
		"barrel": return "Barrel"
		"muzzle": return "Supp"
		"grips": return "Grips"
		"sights": return "Sights"
		"mount": return "Rail"
		"tactical": return "Light"
		"handguard": return "Rail"
		"stock": return "Stock"
		"rsight": return "BUIS"
	return "Part"


static func _short(name: String) -> String:
	var words := name.split(" ")
	return words[words.size() - 1] if words.size() > 1 and name.length() > 10 else name


static func _add(id: String, name: String, short: String, cat: ItemDef.Category, size: Vector2i, kg: float,
		stack: int, value: int, desc: String) -> ItemDef:
	var d := ItemDef.new()
	d.id = id
	d.display_name = name
	d.short_name = short
	d.category = cat
	d.size = size
	d.weight_kg = kg
	d.max_stack = stack
	d.value = value
	d.description = desc
	d.icon_path = ICONS % id
	_defs[id] = d
	return d
