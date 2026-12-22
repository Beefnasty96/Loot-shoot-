extends SceneTree
## FN FAL: its figures (7.62x51 / .308, 21 in, semi / auto at ~650 rpm, 9.4 lb), its own
## 20-round magazine (the M14's doesn't fit, nor its in the M14), its flash hider (off: the
## muzzle at the crown), its parts on the model, full auto, aiming through the aperture and
## the post between its ears at 1.5x, loot, the range, the pawn shop, saves, its hands.
## Run: godot --headless --fixed-fps 60 -s tools/tests/fal_test.gd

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


func _shown(n: String) -> bool:
	var m := _node(n)
	return m != null and m.is_visible_in_tree()


func _on_shot(_a) -> void:
	shots += 1


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		var ball: AmmoType = AmmoDB.get_ammo("308_1_m80")
		var w: Dictionary = WeaponDB.weapon("fal")
		check(w.caliber == ".308 Win" and w.slot == "primary" and w.kind == "rifle" and w.modes == ["semi", "auto"] and w.rpm == 650,
			"FN FAL: 7.62 NATO (.308), primary, semi / auto at 650 rpm")
		check(absf(float(w.barrel_in) - 21.0) < 0.01, "21 in barrel")
		gun = InvItem.fal(ball, 20, true)
		check(gun.wpn_mag.def.id == "mag_fal" and gun.wpn_mag.mag_count == 20 and gun.wpn_mag.def.mag_capacity == 20 and gun.wpn_chamber != null,
			"comes with its 20-round magazine in, one chambered")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(ball, 20, "mag_m14"))
			and not WeaponDB.accepts(InvItem.m14(ball), "magazine", InvItem.magazine(ball, 20, "mag_fal")), "M14 and FAL magazines don't swap")
		check(gun.mods.muzzle.def.id == "fh_fal", "its flash hider on")
		var st: Dictionary = WeaponDB.stats(gun)
		check(absf(st.weight - 4.25) < 0.03 and st.working, "4.25 kg (9.4 lb) without a magazine (%.2f), works" % st.weight)
		var ok := true
		for id in ["fal", "mag_fal", "fh_fal"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun, its magazine and its flash hider")
		var rng := RandomNumberGenerator.new()
		rng.seed = 64
		var n := 0
		for i in 800:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "fal":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != ".308 Win":
					n = -999
		check(n > 6 and n < 50, "FALs turn up as loot, loaded with 7.62 (%d of 800)" % n)
		var bench := false
		var mags := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "fal":
						bench = true
					if it.def.id == "mag_fal":
						mags += 1
		check(bench, "an FN FAL on the range's gun bench")
		check(mags >= 3, "FAL magazines in the supply crate (%d)" % mags)
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"mag_fal\""), "the pawn shop can stock FAL magazines")
		check("fal" in EnemyArms.carried() and EnemyArms.mag_for(InvItem.create("fal")) == "mag_fal", "enemies can carry it, with its magazines")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "fal" and back.wpn_mag.mag_count == 20, "saves and loads")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "FN FAL in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_fal.glb"), "with its own hands")
		var ok := true
		for n in ["Receiver", "Handguard", "Barrel", "Grip", "TriggerGroup", "Trigger", "Selector", "ChargingHandle", "Bolt", "Stock",
				"Magazine", "Part_fh_fal"]:
			if not _shown(n):
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the FAL's parts are on the model, its flash hider on the thread")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.5904) < 0.004 and absf(mz.y) < 0.002, "muzzle at the flash hider's end, 21 in of barrel (%.3f)" % mz.z)
		fa.toggle_mode()
		check(fa.mode == "auto", "Y: AUTO")
		Input.action_press("fire")
	if f == 80:
		Input.action_release("fire")
		print("auto: %d in 1 s" % shots)
		check(shots >= 9 and shots <= 12, "full auto at ~650 rpm (%d in a second)" % shots)
		fa.toggle_mode()
		gun.mods.erase("muzzle")
		fa.refresh()
	if f == 90:
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.5334) < 0.003, "flash hider off: the muzzle at the crown (%.3f)" % mz.z)
		Input.action_press("aim")
	if f == 90 + 150:
		var eye: Vector3 = p.fp_camera.global_position
		var rear := _node("SightRear").global_position
		var front := _node("SightFront").global_position
		var a := (front - eye).normalized().cross((rear - eye).normalized()).length()
		check(a < 0.002, "eye, aperture and post in a line (%.4f)" % a)
		var d: float = eye.distance_to(rear)
		check(d > 0.07 and d < 0.09, "the eye 3 in behind the aperture (%.3f m)" % d)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
