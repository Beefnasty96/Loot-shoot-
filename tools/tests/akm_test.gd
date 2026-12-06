extends SceneTree
## AKM in 7.62x39: the five loads (speeds from its 16.3 in barrel, PS yawing late, M67
## early, US subsonic), the gun's published figures (3.1 kg, 415 mm barrel, 378 mm sight
## radius, sight line 48.5 mm over the bore, 600 rpm), its parts on the model, the safety
## lever moving with the mode, aiming through the real notch and post at 1.5x, a reload
## from the rig with the charge, the side mount with an optic, the can (and US through
## it), saves, and AKMs and their parts as loot and on the range.
## Run: godot --headless --fixed-fps 60 -s tools/tests/akm_test.gd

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
		# ---------------------------------------------------------- ammunition
		var loads := AmmoDB.all_for("7.62x39")
		check(loads.size() == 5, "five 7.62x39 loads (%d)" % loads.size())
		var ps: AmmoType = AmmoDB.get_ammo("762_1_ps")
		var m67: AmmoType = AmmoDB.get_ammo("762_2_m67")
		var us: AmmoType = AmmoDB.get_ammo("762_4_us")
		var v := ps.muzzle_fps * ps.velocity_factor(16.3)
		print("PS from 16.3 in: %d fps" % v)
		check(absf(v - 2330.0) < 5.0, "PS leaves the AKM at ~2,330 fps (710 m/s)")
		check(ps.yaw_neck_in > 9.5 and m67.yaw_neck_in < 5.0, "PS goes 10 in before it yaws, M67 yaws early")
		check(us.muzzle_fps * us.velocity_factor(16.3) < 1125.0, "US is subsonic")
		check(AmmoDB.get_ammo("762_3_7n23").hard_barrier_factor < ps.hard_barrier_factor, "7N23 AP is better through hard cover")
		var ok := true
		for a in loads:
			var d := ItemDB.get_def(a.id)
			ok = ok and d != null and d.is_ammo() and ResourceLoader.exists(d.icon_path)
		check(ok, "loose rounds of each load, each with its icon")
		# ---------------------------------------------------------- the gun
		var w: Dictionary = WeaponDB.weapon("akm")
		check(w.caliber == "7.62x39" and w.slot == "primary" and w.modes == ["semi", "auto"] and w.rpm == 600, "AKM: 7.62x39, primary, SEMI / AUTO at 600 rpm")
		gun = InvItem.ak(ps, 30, true)
		check(gun.wpn_mag.def.id == "mag_akm" and gun.wpn_mag.mag_count == 30, "comes with a 30-round steel magazine in")
		check(not WeaponDB.accepts(gun, "magazine", InvItem.magazine(AmmoDB.get_ammo("556_1_m193"), 30, "mag_stanag")), "a STANAG doesn't go in")
		check(gun.mods.muzzle.def.id == "brake_ak", "the slant brake on the thread")
		var st := WeaponDB.stats(gun)
		check(absf(st.weight - 3.13) < 0.01, "3.1 kg without a magazine (%.2f)" % st.weight)
		check(WeaponDB.stats(gun).recoil > WeaponDB.stats(InvItem.rifle(AmmoDB.get_ammo("556_1_m193"))).recoil, "kicks harder than the M4")
		# ---------------------------------------------------------- parts
		var can := InvItem.create("supp_762")
		check(WeaponDB.accepts(gun, "muzzle", can) and WeaponDB.field_swappable(can), "the 7.62x39 can goes on the thread (field swap)")
		check(not WeaponDB.accepts(gun, "muzzle", InvItem.create("supp_556")), "the 5.56 can doesn't")
		var mnt := InvItem.create("mount_ak")
		check(WeaponDB.accepts(gun, "mount", mnt) and WeaponDB.field_swappable(mnt), "the side mount clamps on (field swap)")
		check(WeaponDB.accepts(mnt, "optic", InvItem.create("rds_micro")) and WeaponDB.accepts(mnt, "optic", InvItem.create("prism_4x")),
			"and takes the red dot or the 4x")
		check(not WeaponDB.accepts(mnt, "optic", InvItem.create("rds_pistol")), "but not the pistol dot")
		# Loot.
		var rng := RandomNumberGenerator.new()
		rng.seed = 47
		var n := 0
		for i in 300:
			var g: InvItem = WeaponDB.loot_long_gun(rng)
			if g.def.id == "akm":
				n += 1
				if g.wpn_mag.mag_count > 0 and g.wpn_mag.mag_ammo.caliber != "7.62x39":
					n = -999
		check(n > 30 and n < 85, "AKMs turn up as loot, loaded with 7.62x39 (%d of 300)" % n)
		var bench_ak := false
		var crate_mags := 0
		for c in rs.get_children():
			if c.is_in_group("loot_container"):
				for e in c.grid.entries:
					var it: InvItem = e.item
					if it.def.id == "akm":
						bench_ak = true
					if it.def.id == "mag_akm":
						crate_mags += 1
		check(bench_ak, "an AKM on the range's gun bench")
		check(crate_mags >= 12, "AK magazines in the supply crate (%d)" % crate_mags)

		p = rs.player
		var eq = p.character.equipment
		eq.weapons.erase("primary")
		eq.arm(gun)
		eq.equip(GearInstance.create("vest", 0))
		var placed := false
		for g in eq.grids(false):
			if g.auto_place(InvItem.magazine(m67, 30, "mag_akm")):
				placed = true
				break
		check(placed, "a spare mag of M67 in the rig")
		p.switch_weapon("rifle")
	if f == 20:
		fa = p.primary_fa
		fa.shot_fired.connect(_on_shot)
		check(fa.gun == gun and p.firearm == fa, "AKM in your hands")
		check(fa.viewmodel.arms_scene.resource_path.ends_with("arms_akm.glb"), "with its own hands (grip, lower handguard)")
		var ok := true
		for n in ["Receiver", "TopCover", "RearSight", "FrontSight", "Barrel", "Handguard", "Stock", "Grip", "TriggerGroup", "Trigger",
				"Selector", "Bolt", "Brake", "Magazine"]:
			if _node(n) == null or not _node(n).is_visible_in_tree():
				ok = false
				print("  missing/hidden: " + n)
		check(ok, "all of the AKM's parts are on the model")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.422) < 0.003 and absf(mz.y) < 0.002, "muzzle at the brake's end, on the bore (%.3f)" % mz.z)
		var radius := _node("SightFront").global_position.distance_to(_node("SightRear").global_position)
		check(absf(radius - 0.378) < 0.003, "378 mm sight radius (%.3f)" % radius)
		var sz := model.to_local(_node("SightFront").global_position).y
		check(absf(sz - 0.0485) < 0.001, "sight line 48.5 mm over the bore (%.4f)" % sz)
		check(fa.mode == "semi", "starts on SEMI")
		sel_semi = _node("Selector").rotation
		Input.action_press("fire")
	if f == 22:
		Input.action_release("fire")
		check(shots == 1, "SEMI: one shot")
	if f == 30:
		check(fa.toggle_mode() == "auto", "Y: AUTO")
	if f == 32:
		check(absf(_node("Selector").rotation.x - sel_semi.x) > deg_to_rad(8.0), "the safety lever moves up a notch for AUTO")
		shots = 0
		Input.action_press("fire")
	if f == 32 + 60:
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
		check(not fa.reloading and fa.chambered != null and fa.chambered.id == "762_2_m67" and fa.mag_count == 29,
			"reload from the rig: the M67 mag, charged (29 + 1)")
		Input.action_press("aim")
	if f == 477 + 70:
		check(_node("RearSight").is_visible_in_tree(), "aimed: through the real notch (no overlay)")
		var a := _aligned()
		check(a < 0.002, "eye, notch and post in a line (%.4f)" % a)
		var want_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(root.get_node("/root/Settings").fov)) / 2.0) / 1.5))
		check(absf(p.fp_camera.fov - want_fov) < 0.5, "iron sights magnify 1.5x (%.1f deg)" % p.fp_camera.fov)
		Input.action_release("aim")
		# Side mount with a red dot, and the can.
		var mnt := InvItem.create("mount_ak")
		mnt.mods.optic = InvItem.create("rds_micro")
		gun.mods.mount = mnt
		gun.mods.muzzle = InvItem.create("supp_762")
		fa.refresh()
	if f == 477 + 90:
		check(fa.viewmodel.weapon.find_child("Part_mount_ak", true, false) != null, "the side mount is on the model")
		check(not _node("Brake").is_visible_in_tree(), "the brake's off for the can")
		var model := fa.viewmodel.weapon.get_child(0) as Node3D
		var mz := model.to_local((fa._parts[0].muzzle as Node3D).global_position)
		check(absf(mz.z + 0.4075 + 0.19) < 0.004, "the can's end 7.5 in past the thread (%.3f)" % mz.z)
		check(fa.stats.sound == "shot_762_supp" and not fa.stats.flash and fa.stats.loudness < 0.5, "suppressed: 40% as loud, no flash")
		check(fa.sight.kind == "optic" and fa.sight.part == "rds_micro", "aims through the red dot on the side mount")
		check(fa.sight.eye.y > 0.08, "the dot sits high over the top cover (%.3f)" % fa.sight.eye.y)
		var back := SaveCodec.item_from(JSON.parse_string(JSON.stringify(SaveCodec.item_to(gun))))
		check(back.def.id == "akm" and back.mods.mount.mods.optic.def.id == "rds_micro" and back.mods.muzzle.def.id == "supp_762", "saves and loads with its parts")
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
