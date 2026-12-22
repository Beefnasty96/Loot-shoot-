extends SceneTree
## StG 44: its figures (7.92x33 Kurz, 16.5 in, 10.1 lb, semi / auto at 550 rpm), the
## 30-round curved magazine, its parts on the model, full auto, aiming through the V notch
## and the hooded post at 1.5x, loot, the range, the pawn shop, saves, its own hands.
## Run: godot --headless --fixed-fps 60 -s tools/tests/stg44_test.gd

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
		var ball: AmmoType = AmmoDB.get_ammo("792k_1_pp43")
		var w: Dictionary = WeaponDB.weapon("stg44")
		check(w.caliber == "7.92x33 Kurz" and w.slot == "primary" and w.kind == "rifle" and w.modes == ["semi", "auto"] and w.rpm == 550,
			"StG 44: 7.92x33 Kurz, primary, semi / auto at 550 rpm")
		check(absf(float(w.barrel_in) - 16.5) < 0.01, "16.5 in barrel")
		check(AmmoDB.all_for("7.92x33 Kurz").size() == 3 and ball.muzzle_fps == 2250.0, "7.92 Kurz: three loads, wartime ball at 2,250 fps")
		check(ball.caliber in Armor.RIFLE_CALIBERS, "7.92 Kurz counts as a rifle round for armour")
		gun = InvItem.stg44(ball, 30, true)
		check(gun.wpn_mag.def.id == "mag_stg44" and gun.wpn_mag.mag_count == 30 and gun.wpn_mag.def.mag_capacity == 30 and gun.wpn_chamber != null,
			"comes with a 30-round magazine in, chambered")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(AmmoDB.get_ammo("762_1_ps"), 30, "mag_akm")), "an AKM magazine doesn't fit")
		var st: Dictionary = WeaponDB.stats(gun)
		check(absf(st.weight - 4.6) < 0.03 and st.working, "10.1 lb without a magazine (%.2f kg), works" % st.weight)
		var ok := true
		for id in ["stg44", "mag_stg44", "792k_1_pp43", "792k_2_fmj124", "792k_3_sp125"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun, its magazine and every Kurz load")
		var rng := RandomNumberGenerator.new()
		rng.seed = 23
		var n := 0
		for i in 600:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "stg44":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "7.92x33 Kurz":
					n = -999
		check(n > 10 and n < 50, "StG 44s turn up as loot, loaded with 7.92 Kurz (%d of 600)" % n)
		var bench := false
		var mags := 0
		var rounds := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "stg44":
						bench = true
					if it.def.id == "mag_stg44":
						mags += 1
					if it.def.caliber == "7.92x33 Kurz" and it.def.category == ItemDef.Category.AMMO:
						rounds += 1
		check(bench, "an StG 44 on the range's gun bench")
		check(mags >= 5 and rounds >= 3, "magazines (%d) and loose Kurz (%d loads) in the supply crate" % [mags, rounds])
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"mag_stg44\"") and src.contains("\"7.92x33 Kurz\""), "the pawn shop can stock its magazines and ammo")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "stg44" and back.wpn_mag.mag_count == 30 and back.wpn_chamber != null, "saves and loads")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "StG 44 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_stg44.glb"), "with its own hands")
		var ok := true
		for n in ["Receiver", "Barrel", "Bolt", "Stock", "Grip", "TriggerGuard", "Trigger", "Magazine", "Muzzle"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the StG 44's parts are on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.4193) < 0.004 and absf(mz.y) < 0.002, "muzzle on the bore, 16.5 in out (%.3f)" % mz.z)
		fa.toggle_mode()
		check(fa.mode == "auto", "Y: AUTO")
		Input.action_press("fire")
	if f == 20 + 60:
		Input.action_release("fire")
		print("auto: %d in 1 s" % shots)
		check(shots >= 8 and shots <= 11, "full auto at ~550 rpm (%d in 1 s)" % shots)
		Input.action_press("aim")
	if f == 80 + 70:
		var a := _aligned()
		check(a < 0.002, "eye, notch and post in a line (%.4f)" % a)
		var eye: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye > 0.22 and eye < 0.32, "the eye over the comb, 10.6 in behind the notch (%.3f m)" % eye)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
