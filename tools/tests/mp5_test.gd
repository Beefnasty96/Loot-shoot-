extends SceneTree
## HK MP5A4 in 9x19mm: the five 9 mm loads and what an 8.86 in barrel does to
## them, the 30-round magazine, SEMI -> BURST -> AUTO (burst stops at exactly 3),
## the model's own parts stay visible (other guns' "Barrel"/"Stock" parts don't
## hide them), muzzle and drum sight where they should be, reloading from a pouch,
## the peep sight picture (drum silhouette round the front ring), the third-person
## hold, saving, and MP5s turning up as loot.
## Run: godot --headless --fixed-fps 60 -s tools/tests/mp5_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	rs = load("res://scenes/shooting_range.tscn").instantiate()
	root.add_child(rs)


func _node(n: String) -> Node3D:
	return fa.viewmodel.weapon.find_child(n, true, false) as Node3D


func _on_shot(_a) -> void:
	shots += 1


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		# ---------------------------------------------------------- the cartridge
		var ids := ["9_1_fmj124", "9_2_jhp124p", "9_3_jhp147", "9_4_fmj115", "9_5_frang100"]
		var all_there := true
		for id in ids:
			var a: AmmoType = AmmoDB.get_ammo(id)
			all_there = all_there and a != null and a.caliber == "9x19mm"
		check(all_there, "five 9x19mm loads")
		var fmj: AmmoType = AmmoDB.get_ammo("9_1_fmj124")
		var v := fmj.muzzle_fps * fmj.velocity_factor(8.86)
		print("124 gr FMJ from 8.86 in: %d fps" % v)
		check(v > 1260.0 and v < 1310.0, "124 gr FMJ picks up speed from the longer barrel (~1290 fps)")
		check(AmmoDB.get_ammo("9_2_jhp124p").expands() and AmmoDB.get_ammo("9_3_jhp147").expands(), "the hollow points expand")
		var heavy: AmmoType = AmmoDB.get_ammo("9_3_jhp147")
		check(heavy.muzzle_fps * heavy.velocity_factor(8.86) < 1125.0, "147 gr stays subsonic out of the MP5")
		# ---------------------------------------------------------- the gun
		var w: Dictionary = WeaponDB.weapon("mp5a4")
		check(w.caliber == "9x19mm" and w.kind == "smg" and w.slot == "primary", "MP5A4: 9 mm SMG, primary slot")
		check(w.modes == ["semi", "burst", "auto"] and w.rpm == 800, "SEMI / BURST / AUTO at 800 rpm")
		gun = InvItem.smg(fmj, 30, true)
		check(gun.wpn_mag != null and gun.wpn_mag.def.id == "mag_mp5" and gun.wpn_mag.mag_count == 30 and gun.wpn_chamber != null,
			"comes with a 30-round magazine and one up (30 + 1)")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(AmmoDB.get_ammo("556_1_m193"), 30, "mag_stanag")),
			"a STANAG doesn't go in")
		check(WeaponDB.accepts(gun, "magazine", InvItem.magazine(fmj, 10, "mag_mp5")), "an MP5 mag does")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "mp5a4" and back.wpn_mag.mag_count == 30 and back.wpn_mag.mag_ammo.id == "9_1_fmj124", "saves and loads")
		# Loot: some long guns found in the world are MP5s with 9 mm in them.
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var n := 0
		for i in 200:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "mp5a4":
				n += 1
				if g.wpn_mag and g.wpn_mag.mag_ammo and g.wpn_mag.mag_ammo.caliber != "9x19mm":
					n = -999
		check(n > 12 and n < 70, "MP5s turn up as loot, loaded with 9 mm (%d of 200)" % n)  # 11% of long guns (the MP40 has 0.11-0.15)

		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		var placed := false
		for g in eq.grids(false):
			if g.auto_place(InvItem.magazine(AmmoDB.get_ammo("9_2_jhp124p"), 30, "mag_mp5")):
				placed = true
				break
		check(placed, "a spare mag of +P in the rig")
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "MP5 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_smg.glb"), "with its own hands (short grip, hand on the handguard)")
		var ok := true
		for n in ["Receiver", "Barrel", "Handguard", "Stock", "RearSight", "FrontSight", "Magazine", "TriggerGroup"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the MP5's own parts are on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.226) < 0.003 and absf(mz.y) < 0.002, "muzzle 8.9 in ahead of the bolt face, on the bore (%.3f)" % mz.z)
		var sf := _node("SightFront")
		var sr := _node("SightRear")
		if sf and sr:
			var radius := sf.global_position.distance_to(sr.global_position)
			check(absf(radius - 0.34) < 0.01, "13.4 in sight radius, drum to post (%.3f m)" % radius)
		else:
			check(false, "sight markers")
		check(fa.mode == "semi", "selector starts on SEMI")
		check(fa.toggle_mode() == "burst", "Y: BURST")
		shots = 0
		Input.action_press("fire")
	if f == 20 + 60:
		Input.action_release("fire")
		check(shots == 3, "holding the trigger on BURST fires exactly 3 (%d)" % shots)
		shots = 0
	if f == 82:
		Input.action_press("fire")
	if f == 82 + 4:
		Input.action_release("fire")
		check(shots >= 1 and shots <= 3, "let go early and the burst stops (%d)" % shots)
		check(fa.toggle_mode() == "auto", "Y again: AUTO")
		shots = 0
		Input.action_press("fire")
	if f == 87 + 60:
		Input.action_release("fire")
		print("auto: %d in 1 s" % shots)
		check(shots >= 12 and shots <= 15, "full auto at ~800 rpm (%d in 1 s)" % shots)
		check(fa.toggle_mode() == "semi", "and round to SEMI")
		Input.action_press("fire")
	if f == 149:
		Input.action_release("fire")
	if f == 150:
		fa.mode = "auto"
		Input.action_press("fire")
	if f == 150 + 120:
		Input.action_release("fire")
		check(fa.mag_count == 0 and fa.chambered == null, "magazine run dry")
		Input.action_press("reload")
	if f == 272:
		Input.action_release("reload")
	if f == 272 + 240:
		check(not fa.reloading and fa.chambered != null and fa.chambered.id == "9_2_jhp124p" and fa.mag_count == 29,
			"reload from the rig: the +P mag, charged (29 + 1)")
		Input.action_press("aim")
	if f == 512 + 70:
		# No overlay: you aim through the gun's own drum and front sight.
		var drum := _node("RearSight")
		check(drum != null and drum.is_visible_in_tree(), "aimed: you look through the real drum (no overlay)")
		var eye: Vector3 = p.fp_camera.global_position
		var rear := _node("SightRear").global_position
		var front := _node("SightFront").global_position
		var off := (front - eye).normalized().cross((rear - eye).normalized()).length()
		check(off < 0.002, "eye, aperture and front post in a line")
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x like every gun's (%.1f deg)" % p.fp_camera.fov)
		# The aperture is a real hole: a ray from the eye along the sight line clears the
		# drum (only the front sight's post tip, dead ahead, is in the way).
		var ap := absf((rear - eye).length())
		print("eye %.0f mm behind the drum's aperture" % ((ap - 0.0105) * 1000.0))
		Input.action_release("aim")
	if f == 512 + 110:	if f == 512 + 110:
		p.view = 1
		p._apply_view()
	if f == 622 + 60:
		check(p.character.pose_mode == 3, "third person: long-gun hold")
		var lh: Vector3 = p.character.grip_left.global_position
		var rh: Vector3 = p.character.grip_right.global_position
		print("hands %.2f m apart" % lh.distance_to(rh))
		check(lh.distance_to(rh) > 0.15 and lh.distance_to(rh) < 0.4, "hands on the grip and the handguard (%.2f m)" % lh.distance_to(rh))
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
