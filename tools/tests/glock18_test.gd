extends SceneTree
## Glock 18: its figures (9mm, 4.49 in, semi / auto at ~1,150 rpm), every Glock 9mm
## magazine fits (17, 19, 33) and the model shows the one that's in, the Glock 30's .45
## magazine doesn't; full auto empties a 19 in about a second; aiming through the notch and
## post at 1.5x; the range, the pawn shop, saves, its own hands.
## Run: godot --headless --fixed-fps 60 -s tools/tests/glock18_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var t0 := 0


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


func _shown(n: String) -> bool:
	var m := _node(n)
	return m != null and m.is_visible_in_tree()


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		var ball: AmmoType = AmmoDB.get_ammo("9_1_fmj124")
		var w: Dictionary = WeaponDB.weapon("glock18")
		check(w.caliber == "9x19mm" and w.slot == "sidearm" and w.kind == "pistol" and w.modes == ["semi", "auto"] and w.rpm == 1150,
			"Glock 18: 9mm sidearm, semi / auto at 1,150 rpm")
		check(absf(float(w.barrel_in) - 4.49) < 0.01, "4.49 in barrel")
		gun = InvItem.glock18(ball, 19, true)
		check(gun.wpn_mag.def.id == "mag_g17_19" and gun.wpn_mag.mag_count == 19 and gun.wpn_chamber != null, "comes with the 19-round magazine in, chambered")
		var ok := true
		for id in ["mag_g17", "mag_g17_19", "mag_g17_33"]:
			ok = ok and WeaponDB.accepts(gun, "magazine", InvItem.magazine(ball, 1, id))
		check(ok, "the 17, the 19 and the 33-round stick all fit")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(AmmoDB.get_ammo("45_1_fmj230"), 10, "mag_g30")), "the Glock 30's .45 magazine doesn't")
		check(ItemDB.get_def("mag_g17_33").mag_capacity == 33 and ItemDB.get_def("mag_g17_33").size == Vector2i(1, 2), "the stick holds 33 and takes 1x2")
		var st: Dictionary = WeaponDB.stats(gun)
		check(absf(st.weight - 0.62) < 0.02 and st.working, "620 g without a magazine (%.3f), works" % st.weight)
		ok = true
		for id in ["glock18", "mag_g17", "mag_g17_19", "mag_g17_33"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun and its three magazines")
		var bench := false
		var sticks := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "glock18":
						bench = true
					if it.def.id == "mag_g17_33":
						sticks += 1
		check(bench and sticks >= 1, "a Glock 18 and a 33-round stick on the range's bench")
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("InvItem.glock18(") and src.contains("\"mag_g17_33\""), "the pawn shop can have one, and its magazines")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "glock18" and back.wpn_mag.mag_count == 19, "saves and loads")
		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("sidearm")
		eq.arm(gun)
		p.switch_weapon("pistol")
	if f == 20:
		fa = p.sidearm_fa if p.get("sidearm_fa") != null else p.firearm
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "Glock 18 in your hand")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_glock18.glb"), "with its own hands")
		var ok := true
		for n in ["Frame", "Slide", "Barrel", "Trigger", "Muzzle"]:
			if not _shown(n):
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of its parts are on the model")
		check(_shown("Mag19") and not _shown("Mag17") and not _shown("Mag33"), "the 19-round magazine shows")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.1136) < 0.004 and absf(mz.y) < 0.002, "muzzle on the bore, 4.5 in out (%.3f)" % mz.z)
		fa.toggle_mode()
		check(fa.mode == "auto", "Y: AUTO")
		Input.action_press("fire")
		t0 = f
	if f == 20 + 30:
		Input.action_release("fire")
		print("auto: %d in 0.5 s" % shots)
		check(shots >= 8 and shots <= 11, "full auto at ~1,150 rpm (%d in 0.5 s)" % shots)
	if f == 20 + 60:
		Input.action_press("fire")
	if f == 20 + 100:
		Input.action_release("fire")
		check(fa.mag_count == 0 and shots == 20, "the 19 + 1 gone in about a second (%d shots)" % shots)
		# Swap to the stick: the model shows it.
		fa.mag_item = InvItem.magazine(AmmoDB.get_ammo("9_1_fmj124"), 33, "mag_g17_33")
		fa.refresh()
	if f == 20 + 110:
		check(_shown("Mag33") and not _shown("Mag19"), "with the 33-round stick in, the stick shows")
		fa.toggle_mode()
		Input.action_press("aim")
	if f == 130 + 70:
		var eye: Vector3 = p.fp_camera.global_position
		var rear := _node("SightRear").global_position
		var front := _node("SightFront").global_position
		var a := (front - eye).normalized().cross((rear - eye).normalized()).length()
		check(a < 0.002, "eye, notch and post in a line (%.4f)" % a)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
