extends SceneTree
## PPSh-41: its figures (7.62x25 Tokarev, 10.6 in, 8 lb, semi / auto at 1,000 rpm, open
## bolt), the Tokarev loads (steel core through soft armour, stopped by plates), the 71-round
## drum and the 35-round box (each shows on the model), full auto, aiming through the notch
## and the hooded post at 1.5x, loot, the range, the pawn shop, saves, its own hands.
## Run: godot --headless --fixed-fps 60 -s tools/tests/ppsh_test.gd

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


func _aligned() -> float:
	var eye: Vector3 = p.fp_camera.global_position
	var rear := _node("SightRear").global_position
	var front := _node("SightFront").global_position
	return (front - eye).normalized().cross((rear - eye).normalized()).length()


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		var ball: AmmoType = AmmoDB.get_ammo("762t_2_fmj86")
		var pst: AmmoType = AmmoDB.get_ammo("762t_1_pst")
		var w: Dictionary = WeaponDB.weapon("ppsh41")
		check(w.caliber == "7.62x25 Tokarev" and w.slot == "primary" and w.kind == "smg" and w.modes == ["semi", "auto"] and w.rpm == 1000,
			"PPSh-41: 7.62x25 Tokarev, primary, semi / auto at 1,000 rpm")
		check(absf(float(w.barrel_in) - 10.6) < 0.01, "10.6 in barrel")
		check(WeaponDB.rig("ppsh41").get("open_bolt", false), "fires from an open bolt")
		check(AmmoDB.all_for("7.62x25 Tokarev").size() == 3 and ball.muzzle_fps == 1640.0 and pst.muzzle_fps == 1650.0,
			"7.62 Tokarev: three loads, ball at 1,640 fps")
		check(Armor.threat(pst) == 1 and Armor.threat(ball) == 0, "steel core beats soft armour (threat 1), ball doesn't (0)")
		gun = InvItem.ppsh(ball, 71, true)
		check(gun.wpn_mag.def.id == "mag_ppsh_71" and gun.wpn_mag.mag_count == 71 and gun.wpn_mag.def.mag_capacity == 71 and gun.wpn_chamber != null,
			"comes with a full 71-round drum in, bolt back")
		var box := InvItem.magazine(ball, 35, "mag_ppsh_35")
		check(box.def.mag_capacity == 35 and WeaponDB.accepts(gun, "magazine", box), "the 35-round box fits too")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(AmmoDB.get_ammo("9_1_fmj124"), 32, "mag_mp40")), "an MP40 magazine doesn't fit")
		var st: Dictionary = WeaponDB.stats(gun)
		check(absf(st.weight - 3.63) < 0.03 and st.working, "8 lb without a magazine (%.2f kg), works" % st.weight)
		var ok := true
		for id in ["ppsh41", "mag_ppsh_71", "mag_ppsh_35", "762t_1_pst", "762t_2_fmj86", "762t_3_jhp85"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun, both magazines and every Tokarev load")
		var rng := RandomNumberGenerator.new()
		rng.seed = 41
		var n := 0
		var boxes := 0
		for i in 1200:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "ppsh41":
				n += 1
				if g.wpn_mag.def.id == "mag_ppsh_35":
					boxes += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "7.62x25 Tokarev":
					n = -999
		check(n > 10 and n < 50 and boxes > 0 and boxes < n, "PPShs turn up as loot, loaded with Tokarev (%d of 1200, %d with the box)" % [n, boxes])
		var bench := false
		var drums := 0
		var boxes2 := 0
		var rounds := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "ppsh41":
						bench = true
					if it.def.id == "mag_ppsh_71":
						drums += 1
					if it.def.id == "mag_ppsh_35":
						boxes2 += 1
					if it.def.caliber == "7.62x25 Tokarev" and it.def.category == ItemDef.Category.AMMO:
						rounds += 1
		check(bench, "a PPSh-41 on the range's gun bench")
		check(drums >= 1 and boxes2 >= 3 and rounds >= 3, "a drum (%d), boxes (%d) and loose Tokarev (%d loads) in the supply crate" % [drums, boxes2, rounds])
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"mag_ppsh_71\"") and src.contains("\"7.62x25 Tokarev\""), "the pawn shop can stock its magazines and ammo")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "ppsh41" and back.wpn_mag.mag_count == 71 and back.wpn_chamber != null, "saves and loads")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "PPSh-41 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_ppsh.glb"), "with its own hands")
		var ok := true
		for n in ["Receiver", "Jacket", "Barrel", "Bolt", "Stock", "TriggerGroup", "Trigger", "Selector", "Magazine", "Muzzle"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the PPSh's parts are on the model")
		check(_node("MagDrum").is_visible_in_tree() and not _node("MagStick").is_visible_in_tree(), "the drum shows, the box doesn't")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.3096) < 0.004 and absf(mz.y) < 0.002, "muzzle on the bore at the compensator (%.3f)" % mz.z)
		if fa.mode != "auto":
			fa.toggle_mode()
		check(fa.mode == "auto", "Y: AUTO")
		Input.action_press("fire")
	if f == 20 + 60:
		Input.action_release("fire")
		print("auto: %d in 1 s" % shots)
		check(shots >= 14 and shots <= 18, "full auto at ~1,000 rpm (%d in 1 s)" % shots)
		Input.action_press("aim")
	if f == 80 + 150:
		var a := _aligned()
		check(a < 0.002, "eye, notch and post in a line (%.4f)" % a)
		var eye: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye > 0.11 and eye < 0.17, "the eye 5.5 in behind the notch (%.3f m)" % eye)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		# The 35-round box in: the box shows on the model, the drum doesn't.
		var box := InvItem.magazine(AmmoDB.get_ammo("762t_2_fmj86"), 35, "mag_ppsh_35")
		gun.wpn_mag = box
	if f == 240:
		check(_node("MagStick").is_visible_in_tree() and not _node("MagDrum").is_visible_in_tree(), "with the box in, the box shows and the drum doesn't")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
