extends SceneTree
## Glock 30 Gen4 in .45 ACP: a holster gun with its 10-round magazine (the Glock 21's
## 13-rounder fits too, and the model shows the longer one), Glock's figures (675 g,
## 3.78 in barrel, 150 mm sight radius), the slide locking back empty, aiming through
## the polymer sights at 1.5x, and its parts: the threaded barrel and the .45 can, the
## optic cut (cover plate, or the adapter plate and the pistol dot, which only goes
## there), a light on the frame's rail. Enemies carry them now and then.
## Run: godot --headless --fixed-fps 60 -s tools/tests/glock30_test.gd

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
		var w: Dictionary = WeaponDB.weapon("glock30")
		check(w.caliber == ".45 ACP" and w.kind == "pistol" and w.slot == "sidearm" and w.modes == ["semi"], "Glock 30: .45 ACP semi-auto, in the holster")
		var fmj: AmmoType = AmmoDB.get_ammo("45_1_fmj230")
		var v30 := fmj.muzzle_fps * fmj.velocity_factor(3.78)
		var v11 := fmj.muzzle_fps * fmj.velocity_factor(5.0)
		print("230 gr FMJ: %d fps from the G30's 3.78 in, %d from the 1911's 5 in" % [v30, v11])
		check(v30 < v11 - 10.0, "the short barrel gives up some speed to the 1911")
		gun = InvItem.glock30(fmj, 10, true)
		check(gun.wpn_mag.def.id == "mag_g30" and gun.wpn_mag.mag_count == 10 and gun.wpn_chamber != null, "comes with a 10-round magazine in, one up: 10 + 1")
		check(WeaponDB.accepts(gun, "magazine", InvItem.magazine(fmj, 13, "mag_g21")), "the Glock 21's 13-rounder fits")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(fmj, 7)), "a 1911 magazine doesn't")
		check(not WeaponDB.accepts(InvItem.pistol(fmj), "magazine", InvItem.magazine(fmj, 10, "mag_g30")), "and its magazines don't go in a 1911")
		check(ItemDB.get_def("mag_g21").size.y == 2 and ItemDB.get_def("mag_g30").size == Vector2i(1, 1), "the 13-rounder takes two squares, the 10 one")
		var st := WeaponDB.stats(gun)
		check(absf(st.weight - 0.675) < 0.005, "675 g without a magazine, Glock's figure (%.3f)" % st.weight)
		check(gun.mods.barrel.def.id == "barrel_g30" and gun.mods.optic_cut.def.id == "cover_g30", "stock barrel, cover plate in the optic cut")
		# ---------------------------------------------------------- parts
		var supp := InvItem.create("supp_45")
		check(not WeaponDB.accepts(gun, "muzzle", supp), "no thread on the stock barrel")
		var tb := InvItem.create("barrel_g30_threaded")
		check(WeaponDB.accepts(gun, "barrel", tb) and WeaponDB.accepts(tb, "muzzle", supp), "the threaded barrel goes in and takes the .45 can")
		check(not WeaponDB.field_swappable(tb), "a barrel swap is workbench work")
		var plate := InvItem.create("plate_g30_rmr")
		check(WeaponDB.accepts(gun, "optic_cut", plate) and not WeaponDB.field_swappable(plate), "the adapter plate goes in the optic cut (workbench)")
		var dot := InvItem.create("rds_pistol")
		check(WeaponDB.accepts(plate, "optic", dot), "the pistol dot goes on the plate")
		check(not WeaponDB.accepts(plate, "optic", InvItem.create("rds_micro")) and not WeaponDB.accepts(plate, "optic", InvItem.create("prism_4x")),
			"rifle optics don't")
		check(not WeaponDB.accepts(InvItem.create("claw_mp5"), "optic", dot), "and the pistol dot doesn't go on a rifle rail")
		check(WeaponDB.accepts(gun, "tactical", InvItem.create("light_m3")), "a light goes on the frame's rail")
		var src := FileAccess.get_file_as_string("res://scripts/ai/enemy.gd")
		check(src.contains("InvItem.glock30"), "enemies carry Glock 30s now and then")

		p = rs.player
		var eq = p.character.equipment
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		var placed := false
		for g in eq.grids(false):
			if g.auto_place(InvItem.magazine(AmmoDB.get_ammo("45_2_jhp230"), 13, "mag_g21")):
				placed = true
				break
		check(placed, "a 13-rounder in the rig")
		p.switch_weapon("pistol")
	if f == 20:
		fa = p.sidearm_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "Glock 30 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_glock30.glb"), "with hands laid on its own grip")
		var ok := true
		for n in ["Frame", "Slide", "Barrel", "Trigger", "Magazine", "MosCover", "Mag10"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of its parts are on the model")
		check(not _node("Mag13").is_visible_in_tree(), "the short magazine shows (not the 13)")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.0956) < 0.002, "muzzle 3.78 in ahead of the breech (%.4f)" % mz.z)
		var radius := _node("SightFront").global_position.distance_to(_node("SightRear").global_position)
		check(absf(radius - 0.150) < 0.002, "150 mm sight radius, Glock's figure (%.3f)" % radius)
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
	# Empty it: ten more, one press each.
	if f > 40 and f < 40 + 10 * 8 + 1:
		if (f - 41) % 8 == 0:
			Input.action_press("fire")
		elif (f - 41) % 8 == 2:
			Input.action_release("fire")
	if f == 140:
		check(shots == 10 and fa.mag_count == 0 and fa.chambered == null, "10 + 1 fired (%d more)" % shots)
		check(fa.slide_locked and absf(_slide_back() - 0.04) < 0.002, "empty: the slide locks back")
		Input.action_press("reload")
	if f == 142:
		Input.action_release("reload")
	if f == 142 + 200:
		check(not fa.reloading and fa.mag_item.def.id == "mag_g21", "reloaded with the 13-rounder from the rig")
		check(fa.chambered != null and fa.mag_count == 12, "the slide dropped on one: 12 + 1")
		check(_node("Mag13").is_visible_in_tree() and not _node("Mag10").is_visible_in_tree(), "the long magazine shows, sticking out under the grip")
		check(absf(_slide_back()) < 0.001, "slide forward")
		Input.action_press("aim")
	if f == 342 + 70:
		check(_node("SightRear").is_visible_in_tree(), "aimed: through the real sights (no overlay)")
		var a := _aligned()
		check(a < 0.002, "eye, notch and post in a line (%.4f)" % a)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		# Workbench: threaded barrel and can, plate and dot, a light.
		var tb := InvItem.create("barrel_g30_threaded")
		tb.mods.muzzle = InvItem.create("supp_45")
		gun.mods.barrel = tb
		var plate := InvItem.create("plate_g30_rmr")
		plate.mods.optic = InvItem.create("rds_pistol")
		gun.mods.optic_cut = plate
		gun.mods.tactical = InvItem.create("light_m3")
		fa.refresh()
	if f == 342 + 90:
		check(not _node("Barrel").is_visible_in_tree() and fa.viewmodel.weapon.find_child("Part_barrel_g30_threaded", true, false) != null,
			"the threaded barrel replaces the stock one")
		check(not _node("MosCover").is_visible_in_tree(), "the cover plate is out")
		var dotn: Node3D = fa.viewmodel.weapon.find_child("Part_rds_pistol", true, false)
		check(dotn != null and _node("Slide").is_ancestor_of(dotn),
			"the dot rides the slide")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.1106 + 0.188) < 0.004, "the can on the thread (muzzle %.3f)" % mz.z)
		check(fa.stats.sound == "shot_45_supp" and not fa.stats.flash, "suppressed")
		check(fa.stats.barrel_in > 4.3, "4.35 in barrel")
		check(fa.sight.kind == "optic" and fa.sight.part == "rds_pistol", "aims through the dot")
		check(absf(fa.sight.eye.y - 0.0264) < 0.001, "its window 14 mm over the plate (%.4f)" % fa.sight.eye.y)
		check(not fa.stats.light.is_empty(), "the light's on the rail")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.mods.optic_cut.mods.optic.def.id == "rds_pistol" and back.mods.barrel.mods.muzzle.def.id == "supp_45"
			and back.wpn_mag.def.id == "mag_g21", "saves and loads with its parts and the 13-rounder")
		Input.action_press("aim")
	if f == 342 + 160:
		var dotn: Node3D = fa.viewmodel.weapon.find_child("Part_rds_pistol", true, false)
		var lens := dotn.find_child("Lens", true, false) as MeshInstance3D
		var eye: Vector3 = p.fp_camera.global_position
		var to_lens: Vector3 = lens.global_transform * lens.get_aabb().get_center() - eye
		var fwd: Vector3 = -p.fp_camera.global_transform.basis.z
		var off: Vector3 = to_lens - fwd * to_lens.dot(fwd)
		check(off.length() < 0.004, "aimed: looking through the dot's window (%.1f mm off)" % (off.length() * 1000.0))
		Input.action_release("aim")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
