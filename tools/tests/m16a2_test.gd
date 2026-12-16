extends SceneTree
## M16A2: its published figures (20 in barrel, 39.63 in long, 19.75 in sight radius,
## 3.4 kg), M855 faster than from the M4, SEMI / BURST (three per pull, never auto),
## the A2 selector moving SAFE / SEMI / BURST, the M4's magazines and muzzle devices,
## its parts on the model, aiming through the real aperture and post at 1.5x, a
## reload, saves, and M16s on the range, in the pawn shop's rack list and as loot.
## Run: godot --headless --fixed-fps 60 -s tools/tests/m16a2_test.gd

var f := 0
var fails := 0
var rs
var p
var fa
var gun
var shots := 0
var sel_semi := Vector3.ZERO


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
		var w: Dictionary = WeaponDB.weapon("m16a2")
		check(w.caliber == "5.56 NATO" and w.slot == "primary" and w.modes == ["semi", "burst"], "M16A2: 5.56, primary, SEMI / BURST (no auto)")
		check(w.barrel_in == 20.0, "20 in barrel")
		var m855: AmmoType = AmmoDB.get_ammo("556_2_m855")
		var v20 := m855.muzzle_fps * m855.velocity_factor(20.0)
		var v14 := m855.muzzle_fps * m855.velocity_factor(14.5)
		print("M855: %d fps from 20 in, %d from 14.5 in" % [v20, v14])
		check(v20 > v14 + 100.0 and v20 > 2950.0, "M855 leaves the 20 in barrel faster than the M4's (%d vs %d fps)" % [v20, v14])
		gun = InvItem.m16(m855, 30, true)
		check(gun.wpn_mag.def.id == "mag_stanag" and gun.wpn_mag.mag_count == 30, "a 30-round STANAG in")
		check(gun.mods.muzzle.def.id == "fh_a2", "the A2 birdcage on the muzzle")
		check(WeaponDB.accepts(gun, "muzzle", InvItem.create("supp_556")) and WeaponDB.accepts(gun, "muzzle", InvItem.create("brake_556")), "takes the M4's muzzle devices")
		check(not gun.mods.has("upper_rail") and not gun.mods.has("handguard") and not gun.mods.has("stock"), "fixed carry handle, handguards and stock: no rail parts")
		var st := WeaponDB.stats(gun)
		check(absf(st.weight - 3.4) < 0.15, "about 3.4 kg (7.5 lb) without a magazine (%.2f)" % st.weight)
		check(st.recoil < WeaponDB.stats(InvItem.rifle(m855)).recoil, "kicks less than the M4")
		check(ResourceLoader.exists(ItemDB.get_def("m16a2").icon_path), "has its icon")
		# Loot, the range and the pawn shop.
		var rng := RandomNumberGenerator.new()
		rng.seed = 47
		var n := 0
		for i in 400:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "m16a2":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "5.56 NATO":
					n = -999
		check(n > 15 and n < 60, "M16s turn up as loot, loaded with 5.56 (%d of 400)" % n)
		var bench := false
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					if (e.item as InvItem).def.id == "m16a2":
						bench = true
		check(bench, "an M16A2 on the range's gun bench")
		check(FileAccess.get_file_as_string("res://scripts/levels/strip_mall.gd").contains("\"m16a2\""), "one in the pawn shop's rack")

		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		for g in eq.grids(false):
			if g.auto_place(InvItem.magazine(AmmoDB.get_ammo("556_1_m193"), 30, "mag_stanag")):
				break
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "M16A2 in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_m16a2.glb"), "with its own hands (left hand on the long handguard)")
		var ok := true
		for nm in ["RearSight", "Handguard", "buttstock", "flash_hider", "Trigger", "Selector", "Bolt", "ChargingHandle", "Magazine"]:
			if _node(nm) == null or not _node(nm).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + nm)
		check(ok, "all of the M16A2's parts are on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var lo := INF
		var hi := -INF
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("@"):
				continue        # the flash sprite and such, not the gun
			var ab: AABB = (mi as MeshInstance3D).get_aabb()
			for k in 8:
				var z := model.to_local((mi as MeshInstance3D).global_transform * ab.get_endpoint(k)).z
				lo = minf(lo, z)
				hi = maxf(hi, z)
		check(absf((hi - lo) / 0.0254 - 39.63) < 0.15, "39.63 in overall (%.2f)" % ((hi - lo) / 0.0254))
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z - lo) < 0.004 and absf(mz.y) < 0.002, "muzzle at the flash hider's end, on the bore (%.3f)" % mz.z)
		var radius := _node("SightFront").global_position.distance_to(_node("SightRear").global_position)
		check(absf(radius / 0.0254 - 19.75) < 0.1, "19.75 in sight radius (%.2f)" % (radius / 0.0254))
		check(fa.mode == "semi", "starts on SEMI")
		sel_semi = _node("Selector").rotation
		Input.action_press("fire")
	if f == 22:
		Input.action_release("fire")
		check(shots == 1, "SEMI: one shot")
	if f == 30:
		check(fa.toggle_mode() == "burst", "Y: BURST")
		check(fa.toggle_mode() == "semi", "Y again: back to SEMI (there's no AUTO)")
		fa.toggle_mode()
	if f == 32:
		check(_node("Selector").rotation.distance_to(sel_semi) > deg_to_rad(60.0), "the selector turns on to BURST")
		shots = 0
		Input.action_press("fire")
	if f == 32 + 60:
		Input.action_release("fire")
		check(shots == 3, "BURST: three shots for one held pull (%d)" % shots)
	if f == 100:
		shots = 0
		Input.action_press("fire")
	if f == 102:
		Input.action_release("fire")
	if f == 130:
		check(shots >= 1 and shots <= 3, "let go early and the burst stops (%d)" % shots)
		fa.toggle_mode()
		Input.action_press("reload")
	if f == 132:
		Input.action_release("reload")
	if f == 132 + 200:
		check(not fa.reloading and fa.mag_count == 30 and gun.wpn_mag.mag_ammo.id == "556_1_m193", "reload from the rig: the M193 mag (%d)" % fa.mag_count)
		Input.action_press("aim")
	if f == 332 + 70:
		check(_node("RearSight").is_visible_in_tree(), "aimed: through the real aperture (no overlay)")
		var a := _aligned()
		check(a < 0.002, "eye, aperture and post in a line (%.4f)" % a)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		gun.mods.muzzle = InvItem.create("supp_556")
		fa.refresh()
	if f == 332 + 90:
		check(not _node("flash_hider").is_visible_in_tree(), "the birdcage comes off for the can")
		check(fa.stats.sound == "shot_556_supp" and not fa.stats.flash, "suppressed: no flash")
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "m16a2" and back.mods.muzzle.def.id == "supp_556", "saves and loads with its can")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
