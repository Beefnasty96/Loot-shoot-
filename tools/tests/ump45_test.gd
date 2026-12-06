extends SceneTree
## HK UMP45: its figures (7.9 in barrel, 690 mm with the stock out, 25 + 1, 600 rpm,
## SEMI / AUTO), .45 ACP from the longer barrel, its parts on the model, the side-folding
## stock (folded: shorter and kicks more; out: shouldered), aiming through the real
## aperture and post at 1.5x, a reload from the rig with the charge, an optic on the top
## rail, the vertical foregrip (its own hands), the light on the side rail (turned onto its
## side), the can, saves, loot, the range and the pawn shop.
## Run: godot --headless --fixed-fps 60 -s tools/tests/ump45_test.gd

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
		var ball: AmmoType = AmmoDB.get_ammo("45_1_fmj230")
		var w: Dictionary = WeaponDB.weapon("ump45")
		check(w.caliber == ".45 ACP" and w.slot == "primary" and w.kind == "smg" and w.modes == ["semi", "auto"] and w.rpm == 600,
			"UMP45: .45 ACP, primary, SEMI / AUTO at 600 rpm")
		var v := ball.muzzle_fps * ball.velocity_factor(7.87)
		var v5 := ball.muzzle_fps * ball.velocity_factor(5.0)
		print("ball from 7.9 in: %d fps (1911: %d)" % [v, v5])
		check(v > v5 + 30.0, "ball is faster from its 7.9 in barrel than from a 1911")
		gun = InvItem.ump(ball, 25, true)
		check(gun.wpn_mag.def.id == "mag_ump45" and gun.wpn_mag.mag_count == 25 and gun.wpn_mag.def.mag_capacity == 25, "comes with a 25-round magazine in")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(ball, 30, "mag_mac10")), "a MAC-10 magazine doesn't go in")
		var stock: InvItem = gun.mods.stock
		check(stock != null and WeaponDB.is_extended(stock), "the stock comes out")
		var st_out: Dictionary = WeaponDB.stats(gun)
		check(absf(st_out.weight - 2.3) < 0.02, "2.3 kg without a magazine (%.2f)" % st_out.weight)
		WeaponDB.toggle_fold(stock)
		var st_fold: Dictionary = WeaponDB.stats(gun)
		check(st_fold.recoil > st_out.recoil * 1.3, "folded it kicks more (%.2f vs %.2f)" % [st_fold.recoil, st_out.recoil])
		check(gun.footprint().x < InvItem.ump(ball).footprint().x, "and it's a square shorter (%s)" % str(gun.footprint()))
		WeaponDB.toggle_fold(stock)
		check(st_out.recoil < WeaponDB.stats(InvItem.machine_pistol(ball)).recoil, "shouldered, it kicks less than a MAC-10")
		# Parts.
		var can := InvItem.create("supp_ump45")
		check(WeaponDB.accepts(gun, "muzzle", can) and WeaponDB.field_swappable(can), "the .45 can goes on the thread (field swap)")
		check(not WeaponDB.accepts(gun, "muzzle", InvItem.create("supp_mp5")), "the MP5's can doesn't")
		check(WeaponDB.accepts(gun, "optic", InvItem.create("holo")) and WeaponDB.accepts(gun, "optic", InvItem.create("rds_micro")), "optics go straight on the top rail")
		check(WeaponDB.accepts(gun, "underrail", InvItem.create("vfg")), "the foregrip goes on the bottom rail")
		check(WeaponDB.accepts(gun, "tactical", InvItem.create("light_m3")), "a light on the side rail")
		var ok := true
		for id in ["ump45", "mag_ump45", "stock_ump", "supp_ump45", "vfg"]:
			ok = ok and ResourceLoader.exists(ItemDB.get_def(id).icon_path)
		check(ok, "icons for the gun, its magazine and its parts")
		# Loot, range, pawn shop.
		var rng := RandomNumberGenerator.new()
		rng.seed = 51
		var n := 0
		for i in 400:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "ump45":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != ".45 ACP":
					n = -999
		check(n > 20 and n < 65, "UMPs turn up as loot, loaded with .45 (%d of 400)" % n)
		var bench_ump := false
		var crate_mags := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "ump45":
						bench_ump = true
					if it.def.id == "mag_ump45":
						crate_mags += 1
		check(bench_ump, "a UMP45 on the range's gun bench")
		check(crate_mags >= 4, "UMP magazines in the supply crate (%d)" % crate_mags)
		var src := FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd")
		check(src.contains("\"mag_ump45\""), "the pawn shop can stock UMP magazines")

		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		var placed := false
		for g in eq.grids(false):
			if g.auto_place(InvItem.magazine(AmmoDB.get_ammo("45_2_jhp230"), 25, "mag_ump45")):
				placed = true
				break
		check(placed, "a spare mag of JHP in the rig")
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "UMP45 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_ump45.glb"), "with its own hands (grip, handguard)")
		var ok := true
		for n in ["Receiver", "FrontSight", "RearSight", "Barrel", "Bolt", "ChargingHandle", "TriggerGroup", "Trigger", "Selector", "Grip",
				"StockOut", "Magazine"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the UMP's parts are on the model")
		check(_node("StockFolded") == null or not _node("StockFolded").is_visible_in_tree(), "the folded stock isn't shown with it out")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.1996) < 0.003 and absf(mz.y) < 0.002, "muzzle at the thread's end, on the bore (%.3f)" % mz.z)
		var sz := model.to_local(_node("SightFront").global_position).y
		check(absf(sz - 0.0621) < 0.001, "sight line 62 mm over the bore (%.4f)" % sz)
		check(fa.mode == "semi", "starts on SEMI")
		Input.action_press("fire")
	if f == 22:
		Input.action_release("fire")
		check(shots == 1, "SEMI: one shot")
	if f == 30:
		check(fa.toggle_mode() == "auto", "Y: AUTO")
		shots = 0
		Input.action_press("fire")
	if f == 30 + 60:
		Input.action_release("fire")
		print("auto: %d in 1 s" % shots)
		check(shots >= 9 and shots <= 11, "full auto at ~600 rpm (%d in 1 s)" % shots)
	if f == 95:
		Input.action_press("fire")
	if f == 95 + 150:
		Input.action_release("fire")
		check(fa.mag_count == 0 and fa.chambered == null, "magazine run dry")
		Input.action_press("reload")
	if f == 247:
		Input.action_release("reload")
	if f == 247 + 230:
		check(not fa.reloading and fa.chambered != null and fa.chambered.id == "45_2_jhp230" and fa.mag_count == 24,
			"reload from the rig: the JHP mag, charged (24 + 1)")
		Input.action_press("aim")
	if f == 477 + 70:
		check(_node("RearSight").is_visible_in_tree(), "aimed: through the real ring on the rear sight (no overlay)")
		var a := _aligned()
		check(a < 0.002, "eye, ring and post in a line (%.4f)" % a)
		var eye_back: float = p.fp_camera.global_position.distance_to(_node("SightRear").global_position)
		check(eye_back > 0.06 and eye_back < 0.12, "stock out: the eye close behind the aperture (%.3f m)" % eye_back)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		# Optic, foregrip, light, can.
		gun.mods.optic = InvItem.create("holo")
		gun.mods.underrail = InvItem.create("vfg")
		gun.mods.tactical = InvItem.create("light_m3")
		gun.mods.muzzle = InvItem.create("supp_ump45")
		fa.refresh()
	if f == 477 + 90:
		var vm = fa.viewmodel.weapon
		check(vm.find_child("Part_holo", true, false) != null and vm.find_child("Part_vfg", true, false) != null, "the holo and the foregrip are on the model")
		var light := vm.find_child("Part_light_m3", true, false) as Node3D
		check(light != null and absf(light.rotation.z - PI / 2.0) < 0.01, "the light's on the right side rail, turned on its side")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_ump45_vfg.glb"), "the left hand moves to the foregrip")
		var model := vm.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.1765 + 0.19) < 0.004, "the can's end 7.5 in past the collar (%.3f)" % mz.z)
		check(fa.stats.sound == "shot_45_supp" and not fa.stats.flash and fa.stats.loudness < 0.3, "suppressed: a quarter as loud, no flash")
		check(fa.sight.kind == "optic" and fa.sight.part == "holo", "aims through the holo on the top rail")
		check(fa.stats.light.size() > 0, "the light works")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "ump45" and back.mods.underrail.def.id == "vfg" and back.mods.optic.def.id == "holo" and WeaponDB.is_extended(back.mods.stock),
			"saves and loads with its parts and the stock out")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
