extends SceneTree
## Beretta M9 in 9mm: a holster gun with its 15-round magazine (the 20-rounder fits too,
## and the model shows the longer one), the published figures (4.9 in barrel, ~950 g,
## 158 mm sight radius), the slide locking back empty, the hammer, aiming through the
## three-dot sights at 1.5x, saving and loading. Enemies and the pawn shop have them.
## Run: godot --headless --fixed-fps 60 -s tools/tests/m9_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var max_back := 0.0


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


func _slide_back() -> float:
	var d: Dictionary = fa._parts[0]
	return (d.slide as Node3D).position.z - (d.slide_rest as Vector3).z


func _aligned() -> float:
	var eye: Vector3 = p.fp_camera.global_position
	var rear := _node("SightRear").global_position
	var front := _node("SightFront").global_position
	return (front - eye).normalized().cross((rear - eye).normalized()).length()


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		var w: Dictionary = WeaponDB.weapon("m9")
		check(w.caliber == "9x19mm" and w.kind == "pistol" and w.slot == "sidearm" and w.modes == ["semi"], "M9: 9mm semi-auto, in the holster")
		var fmj: AmmoType = AmmoDB.get_ammo("9_1_fmj124")
		var v := fmj.muzzle_fps * fmj.velocity_factor(4.92)
		print("124 gr FMJ from the M9's 4.92 in: %d fps" % v)
		check(v > fmj.muzzle_fps, "a little faster than the 4 in reference barrel")
		gun = InvItem.m9(fmj, 15, true)
		check(gun.wpn_mag.def.id == "mag_m9" and gun.wpn_mag.mag_count == 15 and gun.wpn_chamber != null, "comes with a 15-round magazine in, one up: 15 + 1")
		check(WeaponDB.accepts(gun, "magazine", InvItem.magazine(fmj, 20, "mag_m9_20")), "the 20-rounder fits")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(fmj, 30, "mag_mp5")), "an MP5 magazine doesn't")
		check(not WeaponDB.accepts(InvItem.glock30(AmmoDB.get_ammo("45_1_fmj230")), "magazine", InvItem.magazine(fmj, 15, "mag_m9")), "and its magazines don't go in a Glock")
		check(ItemDB.get_def("mag_m9_20").size.y == 2 and ItemDB.get_def("mag_m9").size == Vector2i(1, 1), "the 20-rounder takes two squares, the 15 one")
		var st := WeaponDB.stats(gun)
		check(absf(st.weight - 0.95) < 0.01, "about 950 g without a magazine (%.3f)" % st.weight)
		var src := FileAccess.get_file_as_string("res://scripts/ai/enemy.gd")
		check(src.contains("InvItem.m9"), "enemies carry M9s now and then")
		check(FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd").contains("InvItem.m9"), "the pawn shop sells them")
		check(ResourceLoader.exists("res://assets/icons/m9.png") and ResourceLoader.exists("res://assets/icons/mag_m9_20.png"), "icons for the gun and both magazines")

		p = rs.player
		var eq = p.character.equipment
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		var placed := false
		for g in eq.grids(false):
			if g.auto_place(InvItem.magazine(AmmoDB.get_ammo("9_2_jhp124p"), 20, "mag_m9_20")):
				placed = true
				break
		check(placed, "a 20-rounder in the rig")
		p.switch_weapon("pistol")
	if f == 20:
		fa = p.sidearm_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "M9 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_m9.glb"), "with hands laid on its own grip")
		var ok := true
		for n in ["Frame", "Slide", "Barrel", "Hammer", "Trigger", "Magazine", "Mag15"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of its parts are on the model")
		check(not _node("Mag20").is_visible_in_tree(), "the 15-round magazine shows (not the 20)")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.125) < 0.002, "muzzle 4.92 in ahead of the breech (%.4f)" % mz.z)
		var radius := _node("SightFront").global_position.distance_to(_node("SightRear").global_position)
		check(absf(radius - 0.159) < 0.003, "about 158 mm sight radius (%.3f)" % radius)
		Input.action_press("fire")
	if f == 22:
		Input.action_release("fire")
		check(shots == 1, "one shot")
	if f > 20 and f < 28:
		max_back = maxf(max_back, _slide_back())
	if f == 28:
		check(max_back > 0.02, "the slide runs back (%.0f mm)" % (max_back * 1000.0))
	if f == 40:
		check(absf(_slide_back()) < 0.001, "and home again")
		shots = 0
	# Empty it: fifteen more, one press each.
	if f > 40 and f < 40 + 15 * 8 + 1:
		if (f - 41) % 8 == 0:
			Input.action_press("fire")
		elif (f - 41) % 8 == 2:
			Input.action_release("fire")
	if f == 180:
		check(shots == 15 and fa.mag_count == 0 and fa.chambered == null, "15 + 1 fired (%d more)" % shots)
		check(fa.slide_locked and absf(_slide_back() - 0.05) < 0.002, "empty: the slide locks back")
		Input.action_press("reload")
	if f == 182:
		Input.action_release("reload")
	if f == 182 + 200:
		check(not fa.reloading and fa.mag_item.def.id == "mag_m9_20", "reloaded with the 20-rounder from the rig")
		check(fa.chambered != null and fa.mag_count == 19, "the slide dropped on one: 19 + 1")
		check(_node("Mag20").is_visible_in_tree() and not _node("Mag15").is_visible_in_tree(), "the long magazine shows, sticking out under the grip")
		check(absf(_slide_back()) < 0.001, "slide forward")
		Input.action_press("aim")
	if f == 382 + 70:
		check(_node("SightRear").is_visible_in_tree(), "aimed: through the real sights (no overlay)")
		var a := _aligned()
		check(a < 0.002, "eye, notch and post in a line (%.4f)" % a)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "m9" and back.wpn_mag.def.id == "mag_m9_20", "saves and loads with the 20-rounder in")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
